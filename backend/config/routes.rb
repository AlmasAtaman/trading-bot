Rails.application.routes.draw do
  get "/health", to: "health#show"
  get "/up", to: "health#show"

  namespace :api do
    namespace :v1 do
      # Authentication
      post "auth/register", to: "auth#register"
      post "auth/login", to: "auth#login"
      get "auth/me", to: "auth#me"
      patch "auth/me", to: "auth#update_me"

      # Market Data (accessible to authenticated users)
      get "market_data/symbols", to: "market_data#symbols"
      get "market_data/:symbol", to: "market_data#show", constraints: { symbol: %r{[^/]+} }
      post "market_data/ingest", to: "market_data#ingest"

      # Accounts & nested trading resources
      resources :accounts, only: %i[index show create update] do
        get :portfolio, to: "portfolio#show"
        get :equity_curve, to: "portfolio#equity_curve"
        resources :positions, only: %i[index]

        resources :orders, only: %i[index show create] do
          member do
            post :cancel
            post :execute
          end
        end

        resources :fills, only: %i[index show]
        resources :ledger_entries, only: %i[index] do
          collection do
            get :summary
          end
        end

        resources :strategies, only: %i[index show create update destroy] do
          member do
            post :enable
            post :disable
            post :evaluate
            get :performance
          end
        end

        resources :signals, only: %i[index]
        resources :backtests, only: %i[index show create]

        resource :risk_settings, only: %i[show update], controller: "risk_settings" do
          post :kill_switch
          post :resume_trading
        end

        resources :reconciliations, only: %i[index show create]
        resources :audit_events, only: %i[index]
      end
    end
  end
end
