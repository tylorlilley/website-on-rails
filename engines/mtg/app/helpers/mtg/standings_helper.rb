module Mtg
  module StandingsHelper
    # Returns how many of these events have estimated points
    def estimates_in(events)
      points, game_points = Event.estimates_in(events).values_at("Record", "GP")
      { "points" => points, "game points" => game_points - points }.filter_map do |kind, estimated|
        "#{pluralize(estimated.size, "draft")} where some #{kind} are estimates" if estimated.any?
      end.to_sentence
    end

    # Returns a list of locations as text, without the last comma if it would be after a period
    def list_of_places(locations)
      locations.to_sentence.sub("., and ", ". and ")
    end
  end
end
