class CreateMarketData < ActiveRecord::Migration[8.0]
  def change
    create_table :market_data do |t|
      t.string :symbol, null: false
      t.string :timeframe, null: false, default: "1d"
      t.decimal :open, precision: 18, scale: 6, null: false
      t.decimal :high, precision: 18, scale: 6, null: false
      t.decimal :low, precision: 18, scale: 6, null: false
      t.decimal :close, precision: 18, scale: 6, null: false
      t.decimal :volume, precision: 22, scale: 4, null: false, default: 0
      t.datetime :recorded_at, null: false
      t.string :source, null: false, default: "local_csv"
      t.boolean :is_simulated, null: false, default: true
      t.timestamps null: false
    end

    add_index :market_data, %i[symbol timeframe recorded_at], unique: true, name: "idx_market_data_symbol_tf_time"
    add_index :market_data, %i[symbol recorded_at], name: "idx_market_data_symbol_time"
    add_check_constraint :market_data, "open > 0 AND high > 0 AND low > 0 AND close > 0", name: "chk_market_data_prices_positive"
    add_check_constraint :market_data, "high >= low", name: "chk_market_data_high_gte_low"
    add_check_constraint :market_data, "volume >= 0", name: "chk_market_data_volume_non_negative"
  end
end
