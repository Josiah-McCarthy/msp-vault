class ApplicationController < ActionController::Base
  before_action :require_login

  helper_method :current_user, :current_account

  private

  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end

  def current_account
    current_user&.account
  end

  def require_login
    return if current_user

    redirect_to login_path(return_to: request.fullpath)
  end
end
