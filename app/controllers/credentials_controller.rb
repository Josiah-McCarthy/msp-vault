class CredentialsController < ApplicationController
  def index
    @credentials = current_user.accessible_credentials.includes(:company)

    if params[:q].present?
      @credentials = @credentials.where("credentials.name ILIKE '%#{params[:q]}%'")
    end

    # Plain order(params[:sort]) raised UnknownAttributeReference for "companies.name",
    # so this wraps it in Arel.sql.
    @credentials = @credentials.order(Arel.sql(params[:sort].presence || "credentials.name"))
  end

  def show
    @credential = current_user.accessible_credentials.find(params[:id])
  end

  def new
    @credential = current_account.credentials.new
  end

  def create
    @credential = current_account.credentials.new(credential_params.except(:company_id))
    @credential.company = current_user.accessible_companies.find(credential_params[:company_id])

    if @credential.save
      redirect_to @credential, notice: "Credential saved"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @credential = current_user.accessible_credentials.find(params[:id])
  end

  def update
    @credential = current_user.accessible_credentials.find(params[:id])
    @credential.assign_attributes(credential_params.except(:company_id))
    if credential_params.key?(:company_id)
      @credential.company = current_user.accessible_companies.find(credential_params[:company_id])
    end

    if @credential.save
      redirect_to @credential, notice: "Credential updated"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    current_user.accessible_credentials.find(params[:id]).destroy
    redirect_to credentials_path, notice: "Credential deleted"
  end

  private

  def credential_params
    params.require(:credential).permit(:name, :username, :secret, :url, :notes, :company_id)
  end
end
