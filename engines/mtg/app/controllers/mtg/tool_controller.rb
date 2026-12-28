module Mtg
  # The draft tool for the admin. For everyone else it is a page to watch the event being played.
  class ToolController < ApplicationController
    def show
      no_store
      @live = LiveEvent.current&.for_page(admin: admin?)
      set_up_form if admin?
    end

    private

    # What the form for a new event starts with, and what it suggests or refuses.
    def set_up_form
      @season = Event.current_season
      @groups = Event.last_groups
      @numbers = Event.numbers
      @names = LiveEvent.recent_names
      @players = Player.order(:name).pluck(:name)
      @sets = Event.ids_by_sets.keys.sort # as they were drafted, such as "Amonkhet + Hour of Devastation"
      @location = Event.last_location
      @locations = Event.distinct.order(:location).pluck(:location).compact
    end
  end
end
