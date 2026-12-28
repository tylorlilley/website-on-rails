require_relative '../../../test/test_helper'

# Rails runs this many tests in several processes. Each one deletes its own copy of the database when it is done.
ActiveSupport::TestCase.parallelize_teardown { |worker| Rails.root.glob("db/test.sqlite3_#{worker}{,-shm,-wal}").each(&:delete) }

module Mtg
  # What the draft league's tests share.
  module TestHelper
    JAVASCRIPT = Engine.root.join("test/javascript")

    # Who plays in draft_csv. With BYE_AND_DROPS the first one never plays, which gives the third a bye, and
    # the second one leaves after round 1.
    NAMES = ["Pat Smith", "Sam Jones", "Ann Lee", "Kim Park"].freeze
    BYE_AND_DROPS = { noShows: { 1 => [0] }, drops: { 1 => [1] } }.freeze

    # What a file in the javascript folder prints. It needs Node.
    def node(file, options = {})
      output = IO.popen(["node", JAVASCRIPT.join(file).to_s, options.to_json], err: [:child, :out], &:read).force_encoding("UTF-8")
      assert $?.success?, output
      output
    end

    # The CSV of a finished draft, made by the draft tool's code.
    def draft_csv(options = {})
      node("sample_csv.js", options)
    end

    # Saves a draft from its CSV, or from the options for draft_csv.
    def import(draft = {})
      Import.new(draft.is_a?(String) ? draft : draft_csv(draft)).tap(&:save)
    end

    # Saves a draft from its rounds, with everyone's record and points. Each match is a list of [name, games won, lost, tied, result].
    def draft(number, rounds, multiplayer: false, date: "2020-01-0#{number.last}")
      event = Event.create!(number: number, date: date, multiplayer: multiplayer)
      decks = Hash.new { |saved, name| saved[name] = add_deck(event, name) }
      rounds.each.with_index(1) do |matches, round_number|
        round = event.rounds.create!(number: round_number)
        matches.each.with_index(1) do |rows, position|
          match = round.matches.create!(position: position)
          rows.each do |name, won, lost, tied, result|
            match.match_decks.create!(deck: decks[name], games_won: won, games_lost: lost, games_tied: tied, result: result)
            record, points = { "Win" => [:wins, 3], "Bye" => [:wins, 3], "Loss" => [:losses, 0], "Draw" => [:draws, 1] }.fetch(result)
            decks[name].increment(record).increment(:match_points, points).increment(:game_points, 3 * won + tied).save!
          end
        end
      end
      event
    end

    # Adds a player's deck to an event, with 0 for whatever isn't given.
    def add_deck(event, name, values = {})
      numbers = %i[wins losses draws league_points match_points game_points].index_with(0)
      event.decks.create!(player: Player.find_or_create_by!(name: name), place: 1, **numbers, **values)
    end

    # Marks all of a draft's rounds as estimates, and parts of its standings, in the order of their places.
    def estimate(number, parts)
      event = Event.find_by_number!(number)
      event.rounds.update_all(estimated: "matches")
      event.decks.zip(parts) { |deck, estimated| deck.update!(estimated: estimated) }
    end
  end

  # For the tests of the pages, which need one of these passwords.
  class PageTest < ActionDispatch::IntegrationTest
    include TestHelper

    ADMIN, VIEWER = "example", "Some-server"
    PASSWORDS = { "MTG_DRAFT_ADMIN" => ADMIN, "MTG_DRAFT_VIEWER" => VIEWER }.freeze

    # What a player's totals are called on their own page, in the order of the standings' columns.
    TOTALS = ["Rank", "Events Attended", "League Points per Event", "League Points", "Match Points", "Game Points", "Byes", "Drops"].freeze

    setup do
      @passwords_before = PASSWORDS.to_h { |name, _| [name, ENV[name]] }
      ENV.update(PASSWORDS)
    end

    teardown { ENV.update(@passwords_before) }

    # `session` can be another device's.
    def sign_in(password, page: "/mtg/event", session: self)
      session.post mtg_sign_in_path, params: { password: password, page: page }
    end

    def device(password)
      open_session.tap { |device| sign_in(password, session: device) }
    end

    # Submits a finished draft, as the draft tool does.
    def send_draft(csv = draft_csv, session: self, **params)
      session.post mtg_standings_path, params: { csv: csv, **params }
    end

    def send_file(csv)
      post mtg_standings_path, params: { file: Rack::Test::UploadedFile.new(StringIO.new(csv), "text/csv", original_filename: "drafts.csv") }
    end

    # The text of everything that matches.
    def list(selector)
      css_select(selector).map { |element| element.text.squish }
    end

    # The text of every cell, row by row.
    def rows(selector)
      css_select(selector).map { |row| row.css("th, td").map { |cell| cell.text.squish } }
    end

    # The names on each line of a box of facts.
    def lines(box, phone: false)
      css_select("#{box} > *").map { |line| line.css("dt, label").map { |name| fact_name(name, phone: phone) } }
    end

    # The name of a fact, which can be a shorter one on phones.
    def fact_name(name, phone: false)
      (name.at_css(phone ? ".d-lg-none" : ".d-lg-inline") || name).children.first.text.strip
    end

    # A player's totals on their page, by name.
    def totals
      css_select("#standings dt").map { |name| fact_name(name).delete_suffix(":") }.zip(list("#standings dd")).to_h
    end

    # The buttons at the end of an event's or a player's page, with where they go.
    def steps
      css_select(".steps .btn").map { |button| [button.text, button["href"]] }
    end
  end
end
