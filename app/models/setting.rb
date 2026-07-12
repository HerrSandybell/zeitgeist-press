class Setting < ApplicationRecord
  encrypts :anthropic_api_key

  def self.instance
    first || create!
  end

  def api_key_configured?
    anthropic_api_key.present?
  end
end
