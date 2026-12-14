class ExportsController < ApplicationController
  # The browser extension posts here without a form token.
  skip_before_action :verify_authenticity_token

  def create
    ids = current_user.accessible_credentials.where(id: Array(params[:ids])).pluck(:id)
    path = ExportJob.perform_now(ids, current_account.id)
    redirect_to "/exports/#{File.basename(path)}"
  end
end
