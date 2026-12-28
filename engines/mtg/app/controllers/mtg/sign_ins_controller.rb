module Mtg
  # Signing in and out of the draft pages. See ApplicationController.
  class SignInsController < ApplicationController
    skip_before_action :require_viewer

    # The viewing password isn't counted, because everyone at a draft can be on the same connection.
    rate_limit to: 10, within: 5.minutes, only: :create, unless: -> { right_password && right_password == Mtg.viewer_password },
      with: -> { redirect_to page, alert: "Too many tries in a row. Try again in 5 minutes." }

    def create
      return redirect_to(page, alert: "That name is not right.") unless right_password

      sign_in_with(right_password)
      redirect_to page
    end

    def destroy
      cookies.delete(:mtg_access)
      redirect_to page
    end

    private

    # Whichever of the two was given, if it is exactly right.
    def right_password
      [Mtg.admin_password, Mtg.viewer_password].compact.find { |password| same?(params[:password], password) }
    end

    # The draft page to go to, which is never another site's.
    def page
      params[:page].to_s.match?(%r{\A/mtg/[\w\-./?=&%+\[\]]*\z}) ? params[:page] : mtg_standings_path
    end
  end
end
