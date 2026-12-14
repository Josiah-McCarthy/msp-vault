module Reports
  class Base
    def initialize(account)
      @account = account
    end

    # Raw records the report is built from. Used internally by subclasses.
    def records
      @account.credentials
    end

    def rows
      raise NotImplementedError
    end

    def summary
      { report: self.class.name.demodulize.underscore, count: rows.size }
    end
  end
end
