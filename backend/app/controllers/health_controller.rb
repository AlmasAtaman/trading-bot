class HealthController < ApplicationController
  def show
    db_ok = begin
      ActiveRecord::Base.connection.execute("SELECT 1")
      true
    rescue StandardError
      false
    end

    redis_ok = begin
      redis = Redis.new(url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"), timeout: 1)
      redis.ping == "PONG"
    rescue StandardError
      false
    end

    healthy = db_ok && redis_ok
    render json: {
      status: healthy ? "ok" : "degraded",
      service: "meridian-paper-trading-api",
      simulation_only: true,
      checks: { database: db_ok, redis: redis_ok },
      timestamp: Time.now.utc.iso8601
    }, status: healthy ? :ok : :service_unavailable
  end
end
