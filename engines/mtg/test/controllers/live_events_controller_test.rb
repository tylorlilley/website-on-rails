require_relative '../test_helper'

module Mtg
  # The event being played: what the admin can do with it, and what everyone else sees.
  class LiveEventsControllerTest < PageTest
    STATE = { players: ["Pat Smith", "Sam Jones", "</script><b>Ann Lee"].map { |name| { name: name, colors: "UR" } }, location: "12 Main St",
      season: 6, game: 1, format: "Dominaria", rounds: 3, minutes: 50 }.to_json

    def setup
      LiveEvent.forget_latest # it isn't undone with the database after each test
    end

    test "nobody else can start, change, discard or save it" do
      live = start
      { post: { state: STATE }, patch: { **live, state: "{}" }, delete: live }.each do |method, params|
        watcher.process method, mtg_live_path, params: params, as: :json
        assert_equal 403, watcher.response.status
      end
      send_draft(session: watcher, live: live[:id])
      assert_equal [1, STATE, 0], [LiveEvent.current.version, LiveEvent.current.state, Event.count]
    end

    test "everyone signed in can watch it, without anything to change it with" do
      watcher.get mtg_tool_path
      watcher.assert_select "#mtg-draft-tool p", /No event is being played right now/
      watcher.assert_select "h1", "MTG Drafts"
      start
      watcher.get mtg_tool_path
      watcher.assert_select "h1", "Event in Progress"
      watcher.assert_select "#timer p:first-child #timerRound + #alarmPart #alarmBtn" # "Round 1 - [Turn On Alarm]"
      watcher.assert_select "#timer #clock"
      watcher.assert_select "#setup, #finishDialog, #saveForm, #resultsBtn, #lockBtn, #finishBtn, #reopenBtn, #timerBtn, #minuteBtn, #restartBtn, #discardBtn, #reseatBtn, #colorsBtn", 0
      ["const ADMIN = false;", "Pat Smith"].each { |text| assert_includes watcher.response.body, text }
      ["12 Main St", '"colors"', "</script><b>"].each { |secret| assert_not_includes watcher.response.body, secret }
      get mtg_tool_path
      assert_select "h1", "Event in Progress"
      assert_equal ["Add a Minute", "Restart Timer"], list("#timerBtn ~ button")
      assert_equal ["Restart Timer", "Reshuffle Seats", "Reopen Last Round", "Discard Event", "No"], list("#event .btn.inverted")
      assert_equal ["Save Results", "Finish Round and Pair Next", "Finish Event", "Reopen Last Round"], list("#roundsHost + hr + p .btn")
      assert_equal ["Export CSV", "Discard Event"], list("#roundsHost + hr + p + p .btn")
      assert_equal ["Are you sure?", "Yes", "No"], list("dialog#finishDialog h3, dialog#finishDialog .btn")
      assert_includes response.body, "12 Main St"
    end

    test "pages get each change, but nothing again when it is the same" do
      live = start
      latest = { **live, version: 2 }
      change(live, running: true, elapsed: 5000)
      assert_equal latest.stringify_keys, response.parsed_body
      watcher.get mtg_live_path, params: live
      answer = watcher.response.parsed_body
      assert_equal [2, true, "Dominaria", nil], [answer["version"], answer["timer"]["running"], answer["state"]["format"], answer["state"]["location"]]
      assert_operator answer["timer"]["elapsed"], :>=, 5000
      watcher.get mtg_live_path, params: latest
      assert_equal latest.stringify_keys, watcher.response.parsed_body
      assert_match(/no-store/, watcher.response.headers["Cache-Control"])
    end

    test "open pages don't use the database until something changes" do
      watcher # signs in
      assert_equal [nil, nil], news(nil, nil)
      assert_quiet(nil, nil)
      live = start
      id = live[:id]
      assert_equal [id, 1], news(nil, nil)
      assert_quiet(id, 1)
      change(live, running: true, elapsed: 0)
      assert_response :success
      assert_equal [id, 2], news(id, 1)
      assert_quiet(id, 2)
      change(live) # refused, because it is based on version 1
      assert_response :conflict
      assert_equal [id, 2], news(id, 2)
      change({ **live, version: 2 }, running: false, elapsed: 0)
      assert_equal [id, 3], news(id, 2)
      discard(live)
      assert_equal [nil, nil], news(id, 3)
      assert_quiet(nil, nil)
    end

    test "the timer can change without the event, and the event without the timer" do
      live = start
      change(live, running: true, elapsed: 5000)
      assert_response :success
      change({ **live, version: 2 }, state: state("Ixalan"))
      now = LiveEvent.current
      assert_equal [3, true, 5000, "Ixalan"], [now.version, now.timer_running, now.timer_elapsed, now.details["format"]]
      [{}, { state: "{}" }, { state: "", running: true }].each do |changes|
        change({ **live, version: 3 }, changes)
        assert_response :bad_request
      end
    end

    test "the pages keep nothing on the device" do
      start
      [self, watcher].each do |device|
        device.get mtg_tool_path
        assert_no_match(/localStorage|sessionStorage|No connection/, device.response.body)
      end
    end

    test "a change based on an old version gets the latest one back" do
      live = start
      change(live, state: state("Ixalan"))
      change(live, state: state("Kaldheim"))
      assert_response :conflict
      assert_equal [2, "Ixalan", "12 Main St"], [response.parsed_body["version"], *response.parsed_body["state"].values_at("format", "location")]
      assert_equal "Ixalan", LiveEvent.current.details["format"]
    end

    test "a second event can't start until the first is over" do
      live = start
      post mtg_live_path, params: { state: state("Ixalan") }, as: :json
      assert_response :conflict
      assert_equal [live[:id], "Dominaria"], [response.parsed_body["id"], response.parsed_body["state"]["format"]]
      discard(live)
      assert_response :no_content
      watcher.get mtg_live_path, params: live
      assert_equal({ "id" => nil, "url" => nil }, watcher.response.parsed_body)
      start
      change(live)
      assert_response :gone
    end

    test "something that isn't an event is refused" do
      sign_in ADMIN
      ["", "[]", "{", "{}", '{"players":[1]}', { players: [], notes: "x" * 200_000 }.to_json].each do |state|
        post mtg_live_path, params: { state: state }, as: :json
        assert_response :bad_request
      end
      assert_nil LiveEvent.current
    end

    test "saving it ends it and sends everyone to its page" do
      live = start
      send_draft(live: live[:id])
      assert_redirected_to "/mtg/standings/6.0.1"
      event = Event.sole
      assert_equal LiveEvent.sole.created_at, event.started_at
      assert_operator event.finished_at, :>=, event.started_at
      assert_equal [event.started_at, nil], event.rounds.map(&:started_at) # only round 1 was in what this test submitted
      watcher.get mtg_live_path, params: live
      assert_equal({ "id" => nil, "url" => "/mtg/standings/6.0.1" }, watcher.response.parsed_body)
      change(live)
      assert_equal [410, "/mtg/standings/6.0.1"], [response.status, response.parsed_body["url"]]
      get mtg_tool_path
      assert_select "#setup"
      assert_match(/LAST_NAMES = \["Pat Smith",/, response.body)
    end

    test "another admin can finish it months later, on another device" do
      live = start
      travel 3.months
      get mtg_tool_path
      assert_response :unauthorized # signed out after 30 days
      other = device(ADMIN)
      other.get mtg_tool_path
      other.assert_select "h1", "Event in Progress"
      other.patch mtg_live_path, params: { **live, state: STATE, running: false, elapsed: 0 }, as: :json
      assert_equal 200, other.response.status
      send_draft(session: other, live: live[:id])
      event = Event.sole
      assert_equal ["6.0.1", Date.new(2020, 12, 31), 3.months.ago.to_date, Date.current], [event.number, event.date, event.started_at.to_date, event.finished_at.to_date]
    end

    test "it goes on when saving it doesn't work" do
      live = start
      send_draft(draft_csv(date: "someday"), live: live[:id])
      follow_redirect!
      assert_select "[role=alert]", "Nothing was saved. 6.0.1 needs a date like 2026-12-31."
      assert_equal [live[:id], 0], [LiveEvent.current.id, Event.count]
    end

    test "its number can't be taken while it is being played" do
      live = start
      get mtg_import_path
      assert_select "#import", 0
      send_file(draft_csv)
      assert_redirected_to "/mtg/import"
      follow_redirect!
      assert_select "[role=alert]", "Nothing was saved. Finish or discard the event being played first."
      assert_equal 0, Event.count
      send_draft(live: live[:id])
      assert_redirected_to "/mtg/standings/6.0.1"
      get mtg_import_path
      assert_select "#import"
      post mtg_live_path, params: { state: STATE }, as: :json # from a page that was opened before 6.0.1 was saved
      assert_equal [409, "null"], [response.status, response.body]
      assert_nil LiveEvent.current
    end

    private

    # Someone else's phone, in view-only mode.
    def watcher
      @watcher ||= device(VIEWER)
    end

    def state(format)
      STATE.sub("Dominaria", format)
    end

    # Starts an event as the admin. It returns what the page then says that it is showing.
    def start
      sign_in ADMIN
      post mtg_live_path, params: { state: STATE }, as: :json
      assert_response :created
      response.parsed_body.slice("id", "version").symbolize_keys
    end

    def change(live, changes = { state: STATE })
      patch mtg_live_path, params: { **live, **changes }, as: :json
    end

    def discard(live)
      delete mtg_live_path, params: live.slice(:id), as: :json
    end

    # The event and version that the watcher gets, when these are what their page is showing.
    def news(id, version)
      watcher.get mtg_live_path, params: { id: id, version: version }.compact
      watcher.response.parsed_body.values_at("id", "version")
    end

    def assert_quiet(*shown)
      assert_no_queries { 3.times { assert_equal shown, news(*shown) } }
    end
  end
end
