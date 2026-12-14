module Api
  module V1
    class BaseController < ActionController::API
      before_action :authenticate_token!

      private

      def authenticate_token!
        raw = request.authorization.to_s.delete_prefix("Bearer ").strip
        @api_token = ApiToken.find_by(token: raw)
        head :unauthorized unless @api_token
      end

      def token_account
        @api_token.account
      end
    end
  end
end
