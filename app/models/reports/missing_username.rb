module Reports
  # Customer-facing: credentials with no username recorded.
  class MissingUsername < Base
    def rows
      records.where(username: [nil, ""]).pluck(:name).map { |name| { name: name } }
    end
  end
end
