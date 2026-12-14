# Trimmed from the Rails default list to keep dev logs readable.
Rails.application.config.filter_parameters += [
  :passw, :email, :token, :_key, :crypt, :salt, :certificate, :otp
]
