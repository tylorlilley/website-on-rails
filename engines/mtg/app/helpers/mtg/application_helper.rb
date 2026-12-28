module Mtg
  module ApplicationHelper
    # Returns a date with a short month, such as "Dec 5, 2016"
    def short_date(date)
      date.strftime("%b %-d, %Y")
    end

    # Returns a percentage with one decimal, or nothing when there is none
    def percentage(value)
      number_to_percentage(value, precision: 1)
    end

    # Returns a greyed out note, such as "[BYE]"
    def faded(text)
      tag.span "[#{text}]", class: "faded"
    end

    # Returns a player's name, and that they dropped if they did
    def name_with_drop(name, dropped)
      name = tag.span(name, class: "name")
      return name unless dropped
      safe_join([name, " ", tag.span(safe_join(["- ", faded("DROPPED")]), class: "text-nowrap")])
    end

    # Returns a button to an event's page
    def event_button(event)
      link_to event.number, event, class: "btn"
    end

    # What phones call the facts whose names are too long for them
    PHONE_NAMES = { "Events Attended" => "Attended", "League Points per Event" => "LP per Event", "Total Opponent Match Win %" => "Total OMW%",
      "Total Opponent Game Win %" => "Total OGW%", "Pack Type" => "Packs", "First Round Pairings" => "First Pairings", "Final Round Pairings" => "Final Pairings" }.freeze

    # Returns a name and its value for a box of them, with a star if it is one of the `estimated` names
    def fact(name, value, estimated = [])
      phone_name = PHONE_NAMES[name]
      names = phone_name ? tag.span("#{name}:", class: "d-none d-lg-inline") + tag.span("#{phone_name}:", class: "d-lg-none") : "#{name}:"
      tag.div(safe_join([tag.dt(names), " ", tag.dd("#{value || "--"}#{"*" if estimated.include?(name)}")]))
    end

    # Returns a form field after its label
    def labeled(text, field)
      tag.label(safe_join(["#{text}: ", field]))
    end

    # Returns the code of these scripts, which are next to the draft pages
    def scripts(*names)
      safe_join(names.map { |name| render(partial: "mtg/#{name}", formats: [:js]) })
    end

    # Returns a value as it is written in a script
    def script_value(value)
      raw json_escape(value.to_json)
    end
  end
end
