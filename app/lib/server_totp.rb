require "fileutils"

class ServerTotp
  @mutex = Mutex.new
  @last_used_at = nil

  class << self
    def secret
      env_secret = ENV["SERVER_TOTP_SECRET"].to_s.strip
      return env_secret unless env_secret.empty?

      path = secret_file_path
      return File.read(path).strip if File.file?(path)

      FileUtils.mkdir_p(File.dirname(path))
      generated = ROTP::Base32.random
      File.write(path, "#{generated}\n", perm: 0o600)
      generated
    end

    def current_code
      ROTP::TOTP.new(secret).now
    end

    def verify_one_time!(code)
      return false if code.to_s.strip.empty?

      @mutex.synchronize do
        matched_at = ROTP::TOTP.new(secret).verify(
          code.to_s.strip,
          drift_behind: 30,
          after: @last_used_at
        )
        return false unless matched_at

        @last_used_at = matched_at
        true
      end
    end

    def reset_for_test!
      @mutex.synchronize { @last_used_at = nil }
    end

    private

    def secret_file_path
      if Rails.env.test?
        Rails.root.join("tmp/server_totp_test.secret")
      else
        Rails.root.join("storage/server_totp.secret")
      end
    end
  end
end
