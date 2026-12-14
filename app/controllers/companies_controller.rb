# This controller is the reference pattern: every lookup goes through the
# current user's accessible scope, so both tenant boundaries hold.
class CompaniesController < ApplicationController
  def index
    @companies = current_user.accessible_companies.order(:name)
  end

  def show
    @company = current_user.accessible_companies.find(params[:id])
    @credentials = current_user.accessible_credentials.where(company: @company).order(:name)
  end
end
