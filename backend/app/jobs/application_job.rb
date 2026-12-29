class ApplicationJob < ActiveJob::Base
  retry_on ActiveRecord::Deadlocked, wait: 1.second, attempts: 3
  discard_on ActiveJob::DeserializationError
end
