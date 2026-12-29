require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"

Bundler.require(*Rails.groups)

module Meridian
  class Application < Rails::Application
    config.load_defaults 8.0
    config.api_only = true

    # Always store and compute timestamps in UTC
    config.time_zone = "UTC"
    config.active_record.default_timezone = :utc

    # Use Sidekiq for asynchronous ActiveJob execution
    config.active_job.queue_adapter = :sidekiq

    # Load domain services and serializers cleanly
    config.autoload_lib(ignore: %w[assets tasks])

    # Do not log sensitive fields
    config.filter_parameters += %i[password password_confirmation password_digest token authorization secret]

    # Use SQL schema dump? Ruby schema.rb works well for Rails,
    # and we use :sql format so PostgreSQL triggers and CHECK constraints are faithfully dumped.
    config.active_record.schema_format = :sql
  end
end
