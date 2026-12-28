Rails.application.routes.draw do
  get '/mtg', to: redirect('/mtg/event', status: 302)
  get '/mtg/event', to: 'mtg/tool#show', as: :mtg_tool
  get '/mtg/import', to: 'mtg/events#new'
  get '/mtg/standings', to: 'mtg/standings#index'
  post '/mtg/standings', to: 'mtg/events#create'
  get '/mtg/standings/:number', to: 'mtg/events#show', as: :mtg_event, constraints: { number: /\d+\.\d+\.\d+/ }
  get '/mtg/standings/players/:name', to: 'mtg/players#show', as: :mtg_player
  resource :mtg_live, path: '/mtg/live', controller: 'mtg/live_events', only: [:show, :create, :update, :destroy]
  resource :mtg_sign_in, path: '/mtg/sign-in', controller: 'mtg/sign_ins', only: [:create, :destroy]
end
