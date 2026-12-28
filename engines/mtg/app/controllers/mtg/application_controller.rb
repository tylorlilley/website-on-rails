module Mtg
  # Every draft page asks for one of two passwords, which are only kept in the server's environment. The
  # viewing one shows the pages, and the admin one can also run, save and import events. There are no
  # user accounts: the device gets an encrypted cookie that says which of the two it gave.
  class ApplicationController < ::ApplicationController
    before_action :require_viewer
    helper_method :admin?

    private

    def admin?
      gave?(Mtg.admin_password)
    end

    def viewer?
      admin? || gave?(Mtg.viewer_password)
    end

    def require_viewer
      ask_for_password unless viewer?
    end

    def require_admin
      ask_for_password("Only the admin can open that page.") unless admin?
    end

    # In place of the page, which it goes back to after signing in.
    def ask_for_password(problem = nil)
      return head(:forbidden) if !request.get? || request.format.json?

      flash.now[:alert] ||= problem
      render "mtg/sign_ins/new", formats: :html, status: :unauthorized
    end

    # Changing a password signs out every device that used it.
    def sign_in_with(password)
      cookies.encrypted[:mtg_access] = { value: proof_of(password), expires: 30.days, httponly: true, same_site: :lax }
    end

    def gave?(password)
      password.present? && same?(cookies.encrypted[:mtg_access], proof_of(password))
    end

    def proof_of(password)
      Digest::SHA256.hexdigest(password)
    end

    def same?(given, right)
      ActiveSupport::SecurityUtils.secure_compare(given.to_s, right)
    end
  end
end
