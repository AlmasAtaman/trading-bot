# frozen_string_literal: true

module Strategies
  class BaseStrategy
    SignalDecision = Data.define(:signal_type, :metadata)

    attr_reader :config

    def initialize(config = {})
      @config = default_config.merge((config || {}).transform_keys(&:to_s))
    end

    def default_config
      {}
    end

    def self.validate_config(_config)
      []
    end

    # Receives chronological array of market bars visible AT OR BEFORE the current simulated time.
    # Strictly no look-ahead bias: callers must never pass future bars.
    def evaluate(_bars)
      raise NotImplementedError
    end

    def order_quantity
      ApplicationRecord.to_decimal(@config.fetch("order_quantity", 10))
    end

    def minimum_bars_required
      raise NotImplementedError
    end
  end
end
