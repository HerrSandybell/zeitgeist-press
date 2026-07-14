Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  resources :newspapers, only: [] do
    resources :editions, only: [ :show ] do
      resources :comments, only: [ :create ]
    end
  end

  resources :stories, only: [] do
    member do
      get :full, action: :show_full
    end
  end

  namespace :gm do
    resource :settings, only: [ :show, :update ]
    resource :import, only: [ :new, :create ]
    resources :stories, only: [] do
      member do
        get :full, action: :show_full
      end
    end
    resources :editions, only: [ :index, :new, :create, :show ] do
      member do
        post :publish
        post :retry_generation
      end
      collection do
        get :derived_phase
      end
      resources :revisions, only: [ :create ]
    end
  end

  resource :theme, only: [ :update ]

  root "editions#show_current"
end
