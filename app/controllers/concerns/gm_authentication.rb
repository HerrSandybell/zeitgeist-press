module GmAuthentication
  extend ActiveSupport::Concern

  class << self
    attr_writer :strategy

    def strategy
      @strategy ||= GmAuth::HttpBasicStrategy.new
    end
  end

  included do
    before_action :authenticate_gm!
  end

  private

  def authenticate_gm!
    GmAuthentication.strategy.authenticate!(self)
  end
end
