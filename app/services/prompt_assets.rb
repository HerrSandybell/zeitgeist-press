module PromptAssets
  ROOT = Rails.root.join("app/prompts")

  MissingVoice = Class.new(StandardError)

  class << self
    def setting_brief
      read("setting_brief.md")
    end

    def reference
      read("reference.md")
    end

    def voice_for(newspaper)
      path = ROOT.join("voices", "#{newspaper.name.parameterize}.md")
      raise MissingVoice, "no voice asset for #{newspaper.name.inspect} (expected #{path})" unless path.exist?

      path.read
    end

    private

    def read(relative)
      ROOT.join(relative).read
    end
  end
end
