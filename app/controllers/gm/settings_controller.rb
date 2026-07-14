module Gm
  class SettingsController < BaseController
    def show
      @setting = Setting.instance
    end

    def update
      @setting = Setting.instance

      if clear_requested?
        @setting.update!(anthropic_api_key: nil)
        redirect_to gm_settings_path, notice: "API key cleared."
      elsif submitted_key.present?
        @setting.update!(anthropic_api_key: submitted_key)
        redirect_to gm_settings_path, notice: "API key saved."
      else
        flash.now[:alert] = "Enter a key, or tick the clear box to remove the stored one."
        render :show, status: :unprocessable_entity
      end
    end

    private

    def submitted_key
      params.dig(:setting, :anthropic_api_key)
    end

    def clear_requested?
      params.dig(:setting, :clear_api_key) == "1"
    end
  end
end
