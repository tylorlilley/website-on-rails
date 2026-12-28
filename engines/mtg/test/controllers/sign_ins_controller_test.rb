require_relative '../test_helper'

module Mtg
  # Who can see the draft pages, and who can change things on them.
  class SignInsControllerTest < PageTest
    def setup
      import
    end

    test "every draft page asks for a password first" do
      [*pages, "/mtg/import", "/mtg/standings/9.9.9"].each { |page| assert_closed(page) }
      get "/mtg/live", headers: { "Accept" => "application/json" }
      assert_equal [403, ""], [response.status, response.body]
      get "/mtg/event", headers: { "Accept" => "*/*" } # what a link preview asks for
      assert_response :unauthorized
      assert_select "#signIn"
    end

    test "the rest of the site stays open, with a link to the current event" do
      get root_path
      assert_response :success
      assert_select "nav a[href='/mtg/event']", "Events"
      get "/mtg"
      assert_redirected_to "/mtg/event"
    end

    test "the viewing password opens the pages, without anything to change them with" do
      sign_in VIEWER
      pages.each do |page|
        get page
        assert_response :success
        assert_select "#signIn, #setup, #saveForm, #import", 0
      end
      get "/mtg/import"
      assert_response :unauthorized
      assert_select "[role=alert]", "Only the admin can open that page."
      post "/mtg/live", params: { state: { players: [] }.to_json }, as: :json
      assert_response :forbidden
    end

    test "the admin password opens everything" do
      sign_in ADMIN
      pages.each do |page|
        get page
        assert_response :success
      end
      assert_select "#setup"
      get "/mtg/import"
      assert_select "#import"
    end

    test "every page ends with a line, the current event and signing out" do
      sign_in ADMIN
      [*pages, "/mtg/import"].each do |page|
        get page
        assert_equal ["signOut"], css_select(".mtg > .content > *:last-child").map { |last| last["id"] }, page
        if page == "/mtg/event" # there it is the only link to the standings, and has no link to itself
          assert_select "a.btn[href='/mtg/event']", 0
          assert_equal ["All Standings"], list("a.btn[href='/mtg/standings']")
          assert_select "#signOut hr + p a.btn[href='/mtg/standings']:first-child"
        else
          assert_select "#signOut hr + p a.btn[href='/mtg/event']:first-child", "View Current Event"
        end
        assert_select "#signOut hr + p a + button.btn.inverted", "Sign Out"
        assert_select "#signOut input[name=page][value='#{page}']"
      end
    end

    test "only the admin gets a link to the import page, before signing out" do
      sign_in VIEWER
      pages.each do |page|
        get page
        assert_select "a[href='/mtg/import']", 0
      end
      sign_in ADMIN
      pages.each do |page|
        get page
        assert_select "#signOut p a + a.btn[href='/mtg/import']", "Import Drafts"
      end
      get "/mtg/import"
      assert_select "a[href='/mtg/import']", 0
    end

    test "it has to be exactly right" do
      ["some-server", "Some-server ", " Some-server", "Some server", "Some-serve", "", "Example"].each do |password|
        sign_in password
        assert_redirected_to "/mtg/event"
        follow_redirect!
        assert_select "[role=alert]", "That name is not right."
        assert_response :unauthorized
      end
    end

    test "signing in goes back to the page that was asked for, but never to another site" do
      get "/mtg/standings?type%5B%5D=1v1&from=2020-01-01"
      sign_in VIEWER, page: css_select("#signIn input[name=page]").first["value"]
      assert_redirected_to "/mtg/standings?type%5B%5D=1v1&from=2020-01-01"
      ["https://example.com/", "//example.com/mtg", "/posts", "/mtg\nhttps://example.com", nil].each do |other|
        sign_in VIEWER, page: other
        assert_redirected_to "/mtg/standings"
      end
    end

    test "a device stays signed in for a month" do
      sign_in VIEWER
      travel 29.days
      get "/mtg/event"
      assert_response :success
      travel 2.days
      assert_closed "/mtg/event"
    end

    test "signing out, or changing the password, closes the pages again" do
      sign_in VIEWER
      delete "/mtg/sign-in", params: { page: "/mtg/event" }
      assert_redirected_to "/mtg/event"
      assert_closed "/mtg/event"
      sign_in VIEWER
      ENV["MTG_DRAFT_VIEWER"] = "Another-server"
      assert_closed "/mtg/event"
    end

    test "an empty password never works, even when none is set" do
      PASSWORDS.each_key { |name| ENV.delete(name) }
      sign_in ""
      follow_redirect!
      assert_response :unauthorized
      assert_select "#signIn", 0
      assert_select "p", /no password is set on the server/
    end

    test "nothing about who signed in is saved" do
      counts = -> { ApplicationRecord.connection.tables.to_h { |table| [table, ApplicationRecord.connection.select_value("SELECT COUNT(*) FROM #{table}")] } }
      before = counts.call
      sign_in VIEWER
      sign_in ADMIN
      assert_equal before, counts.call
      assert_no_match(/#{VIEWER}|#{ADMIN}/, cookies.to_hash["mtg_access"])
    end

    private

    def pages
      ["/mtg/standings", "/mtg/standings/6.0.1", "/mtg/standings/players/#{Player.first.to_param}", "/mtg/event"]
    end

    # The page asks for a password, and shows nothing else about the league.
    def assert_closed(page)
      get page
      assert_response :unauthorized
      assert_select "#signIn label", "Enter the name of the discord server to access its events:"
      assert_select "#signIn input[type=password]", 1
      assert_select "#mtg-draft-sign-in"
      ["Pat Smith", "Dominaria", "6.0.1</", "12 Main St"].each { |detail| assert_not_includes response.body, detail }
    end
  end
end
