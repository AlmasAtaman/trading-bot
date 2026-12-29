# frozen_string_literal: true

module Auth
  class TokenService
    ALGORITHM = "HS256"

    def self.secret
      ENV["JWT_SECRET"].presence ||
        (Rails.env.production? ? raise("JWT_SECRET must be set in production") : Rails.application.secret_key_base)
    end

    def self.expiration_hours
      ENV.fetch("JWT_EXPIRATION_HOURS", 24).to_i
    end

    def self.encode(user)
      now = Time.now.utc.to_i
      payload = {
        sub: user.id,
        email: user.email,
        iat: now,
        exp: now + (expiration_hours * 3600)
      }
      JWT.encode(payload, secret, ALGORITHM)
    end

    def self.decode(token)
      return nil if token.blank?

      decoded, = JWT.decode(token, secret, true, algorithm: ALGORITHM)
      decoded
    rescue JWT::DecodeError, JWT::ExpiredSignature
      nil
    end
  end
end
