class ExportsController < ApplicationController
  # The browser extension posts here without a form token.
  skip_before_action :verify_authenticity_token

  def create
    path = ExportJob.perform_now(Array(params[:ids]), current_account.id)
    redirect_to "/exports/#{File.basename(path)}"
  end
end
