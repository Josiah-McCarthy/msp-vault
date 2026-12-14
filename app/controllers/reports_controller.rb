class ReportsController < ApplicationController
  AVAILABLE = %w[Reports::CredentialAge Reports::MissingUsername].freeze

  # GET /reports                                      -> list of reports
  # GET /reports?type=Reports::CredentialAge&view=rows -> JSON report
  def index
    return render(:index) if params[:type].blank?

    report = params[:type].constantize.new(current_account)
    render json: report.public_send(params.fetch(:view, "rows"))
  end
end
