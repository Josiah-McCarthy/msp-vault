module Api
  module V1
    # Used by the browser extension. Returns the token's MSP credentials with their URLs.
    class AutofillController < BaseController
      def index
        credentials = token_account.credentials.includes(:company).where.not(url: [nil, ""])
        render json: credentials.map { |c|
          { id: c.id, name: c.name, company: c.company.name, url: c.url, username: c.username, secret: c.secret }
        }
      end
    end
  end
end
