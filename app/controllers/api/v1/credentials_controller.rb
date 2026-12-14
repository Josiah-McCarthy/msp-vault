module Api
  module V1
    class CredentialsController < BaseController
      FIELDS = %i[id company_id name username secret url].freeze

      # GET /api/v1/credentials?company_id=3
      def index
        credentials = token_account.credentials.where(company_id: params[:company_id])
        render json: credentials.as_json(only: FIELDS)
      end

      # GET /api/v1/credentials/:id
      def show
        credential = token_account.credentials.find(params[:id])
        render json: credential.as_json(only: FIELDS)
      end
    end
  end
end
