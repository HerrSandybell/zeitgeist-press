module GmAuth
  class HttpBasicStrategy
    REALM = "Zeitgeist Press GM".freeze

    def authenticate!(controller)
      expected_name = expected_username
      expected_pass = expected_password

      # Fail closed: no configured credentials means no access.
      if expected_name.blank? || expected_pass.blank?
        return controller.request_http_basic_authentication(REALM)
      end

      authenticated = controller.authenticate_with_http_basic do |name, password|
        ActiveSupport::SecurityUtils.secure_compare(name, expected_name) &
          ActiveSupport::SecurityUtils.secure_compare(password, expected_pass)
      end

      controller.request_http_basic_authentication(REALM) unless authenticated
    end

    private

    def expected_username
      ENV["GM_USERNAME"].presence || Rails.application.credentials.dig(:gm_auth, :username)
    end

    def expected_password
      ENV["GM_PASSWORD"].presence || Rails.application.credentials.dig(:gm_auth, :password)
    end
  end
end
