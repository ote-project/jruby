require_relative 'control_proto/invocation_pb'

require 'socket'

module Dse
  def self.is_invocation_in_progress
    @is_invocation_in_progress
  end

  # Returns true if a new invocation is started, false if no more invocations.
  # It's not mandatory to call this method in env mode.
  def self.start_new_invocation
    return false if @done

    @cached_var_values = {}
    if tunnel?
      @tunnel_socket ||= @tunnel_server.accept
      pb_json = @tunnel_socket.gets&.chomp
      if pb_json.nil? || pb_json.empty?
        @tunnel_socket.close
        @tunnel_socket = nil
        @invocation_pb = nil
        @is_invocation_in_progress = false
        @done = true
        return false
      end
      @invocation_pb = ControlProto::Invocation.decode_json(pb_json)
    else  # Invoking using environment variables.
      if @is_invocation_in_progress
        # In this setting, only one invocation is possible -- so we're done.
        @is_invocation_in_progress = false
        @done = true
        return false
      end
      # No other initialization needed -- we'll just be reading from environment variables.
    end
    @is_invocation_in_progress = true
    @invocation_id += 1
  end

  def self.invocation_id
    @invocation_id
  end

  # Returns an array of strings, each a SQL statement.
  def self.get_db_setup_stmts
    if !@is_invocation_in_progress && !tunnel?
      start_new_invocation
    end

    raise "invocation not in progress" unless @is_invocation_in_progress
    if tunnel?
      fail "@invocation_pb should be non-nil" if @invocation_pb.nil?
      @invocation_pb.db_setup_stmts
    else
      db_in_file = ENV["DSE_DB_IN_PATH"]
      db_in_content_from_env = ENV["DSE_DB_IN"]
      db_in_content =
        if db_in_file.nil?
          db_in_content_from_env || ""
        else
          raise "DSE_DB_IN and DSE_DB_IN_PATH cannot both be specified" unless db_in_content_from_env.nil?
          File.read(db_in_file)
        end
      db_in_content.lines
    end
  end

  def self.get_input_int(name)
    s = get_input(name, default = "0")
    Integer(s).to_symbolic_var(name)
  end

  def self.get_input_str(name)
    s = get_input(name, default = "")
    s.to_symbolic_var(name)
  end

  def self.get_input_ts(name)
    s = get_input(name, default = "0")
    Time.at(Integer(s)).to_symbolic_var(name)
  end

  # Takes a block tha computes the variable's value for the first time.
  # Variable caching is per invocation.  If no invocation is in progress, the block is executed and its value returned
  # without turning it into a symbolic variable.
  def self.get_cached_var(name)
    return yield unless @is_invocation_in_progress
    name = name.to_sym
    # We cache the _value_ of the variable, not the symbolic variable itself.
    value = if @cached_var_values.has_key?(name)
              @cached_var_values[name]
            else
              @cached_var_values[name] = yield
            end

    # This creates a fresh symbolically-tracked copy of the value.
    # We avoid caching the symbolic copy itself to defend against the caller mutating the symbolic copy.
    value.to_symbolic_var(name.to_s)
  end

  def self.write_transcript(recorder)
    raise "invocation not in progress" unless @is_invocation_in_progress

    # Make sure that once the transcript is written, stdout and stderr will also be available.
    STDOUT.flush
    STDERR.flush

    if tunnel?
      fail "@tunnel_socket should be non-nil" if @tunnel_socket.nil?
      result = ControlProto::Result.new(transcript: recorder.transcript)
      # Remove control characters so that newline can indicate end of transcript.
      result_json = ControlProto::Result.encode_json(result).gsub(/\p{Cntrl}/, '')
      @tunnel_socket.puts(result_json)
    else
      File.write(ENV.fetch("DSE_OUT_PATH"), recorder.transcript_json)
    end
  end

  def self.do_include_stacktrace
    !ENV["DSE_INCLUDE_STACKTRACE"].nil?
  end

  private
  TUNNEL_PATH = ENV["DSE_TUNNEL_PATH"]  # path to domain socket; nil if invoking using environment variables.
  ENV_INPUT_PREFIX = "DSE_IN_"

  @done = false  # true if no more invocations are allowed.
  @is_invocation_in_progress = false
  @invocation_id = -1
  @tunnel_server = if TUNNEL_PATH then UNIXServer.new(TUNNEL_PATH) else nil end
  @tunnel_socket = nil
  @invocation_pb = nil
  @cached_var_values = {}

  def self.tunnel?
    !TUNNEL_PATH.nil?
  end

  # Returns string or nil.
  def self.get_input(name, default = nil)
    if !@is_invocation_in_progress && !tunnel?
      # Implicitly start the first invocation of env mode.
      start_new_invocation
    end

    raise "invocation not in progress" unless @is_invocation_in_progress
    if tunnel?
      fail "@invocation_pb should be non-nil" if @invocation_pb.nil?
      s = @invocation_pb.input_vars[name]
    else
      s = ENV["#{ENV_INPUT_PREFIX}#{name}"]
    end

    if s.nil?
      default
    else
      s
    end
  end
end
