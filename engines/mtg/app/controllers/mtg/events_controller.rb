module Mtg
  class EventsController < ApplicationController
    skip_before_action :require_viewer, only: :create # it says what happened to the draft instead
    before_action :require_admin, only: :new
    rescue_from(Import::Error) { |error| refuse(error.message) }

    def show
      @event = Event.includes(:sets, decks: :player, rounds: { matches: { match_decks: :player } }).find_by_number!(params[:number])
    end

    # The form for importing files. The draft tool has its own form.
    def new
      @live = LiveEvent.current
    end

    # A file could have the number of the event being played, which then couldn't be saved.
    def create
      return refuse("Sign in as the admin first.") unless admin?
      return refuse("Finish or discard the event being played first.") if LiveEvent.where.not(id: params[:live]).current

      import = Import.new(params[:csv] || params[:file].try(:read))
      Event.transaction do
        import.save
        LiveEvent.find_by(id: params[:live])&.finish(import.events.first)
      end
      redirect_to import.events.one? ? import.events.first : mtg_standings_path, notice: helpers.import_summary(import)
    end

    private

    # Goes back to the form that was used: the tool sends its CSV as text, and the import form sends a file.
    def refuse(problem)
      redirect_to params.key?(:csv) ? mtg_tool_path : mtg_import_path, alert: "Nothing was saved. #{problem}"
    end
  end
end
