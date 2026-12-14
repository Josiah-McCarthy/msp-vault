Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "dashboard#show"

  get    "login",  to: "sessions#new"
  post   "login",  to: "sessions#create"
  delete "logout", to: "sessions#destroy"

  resources :credentials
  resources :companies, only: %i[index show]
  resource  :profile, only: %i[edit update], controller: "users"
  resources :reports, only: %i[index]
  resources :exports, only: %i[create]

  namespace :api do
    namespace :v1 do
      resources :credentials, only: %i[index show]
      get "autofill", to: "autofill#index"
    end
  end
end
