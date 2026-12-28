module Mtg
  # What the draft tool's page sends and asks for while an event is being played, all as JSON.
  class LiveEventsController < ApplicationController
    before_action :no_store
    before_action :require_admin, except: :show
    before_action :require_right_changes, only: [:create, :update]
    before_action :find_live_event, only: [:update, :destroy]

    # `id` and `version` are what the page is showing. If that is the latest, it only gets those back,
    # without using the database.
    def show
      id, version = params.values_at(:id, :version).map { |number| number&.to_i }
      return render json: { id: id, version: version } if LiveEvent.latest?(id, version)

      render json: LiveEvent.current&.for_page(admin: admin?) || gone
    end

    # If it can't start, the answer is the one already being played, or null when its number is taken.
    def create
      started = LiveEvent.start(params[:state])
      render json: (started || LiveEvent.current)&.for_page(admin: true), status: started ? :created : :conflict
    end

    def update
      if @live.change(params[:version].to_i, state: params[:state], timer: timer)
        render json: { id: @live.id, version: @live.version }
      else
        render json: @live.reload.for_page(admin: true), status: :conflict
      end
    end

    def destroy
      @live.destroy!
      head :no_content
    end

    private

    # The event, the timer or both.
    def require_right_changes
      head :bad_request unless params.key?(:state) ? LiveEvent.right_state?(params[:state]) : timer
    end

    # It can already have been saved or discarded, even from another device.
    def find_live_event
      @live = LiveEvent.current
      render json: gone, status: :gone unless @live && @live.id == params[:id].to_i
    end

    # With the saved event's page, if the one the page was showing was saved.
    def gone
      saved = LiveEvent.find_by(id: params[:id])&.event
      { id: nil, url: saved && mtg_event_path(saved) }
    end

    def timer
      { running: params[:running] == true, elapsed: params[:elapsed].to_i } if params.key?(:running)
    end
  end
end
