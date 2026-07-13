# The transport seam: the only class that touches the anthropic gem.
# Tests substitute a fake at this boundary; nothing else in the app
# knows the SDK exists.
class AnthropicClient
  Error = Class.new(StandardError)
  MissingKey = Class.new(Error)
  ParseError = Class.new(Error)

  # Streams the response, yielding each completed story object as it
  # arrives, and returns the fully parsed payload.
  def generate(request)
    scanner = StoryStreamScanner.new
    buffer = +""

    stream = sdk.messages.stream(**request)
    stream.text.each do |delta|
      buffer << delta
      scanner.feed(delta) { |story| yield story if block_given? }
    end

    JSON.parse(buffer)
  rescue Anthropic::Errors::APIError => e
    raise Error, "Anthropic API error: #{e.message}"
  rescue JSON::ParserError => e
    raise ParseError, "response was not valid JSON: #{e.message}"
  end

  # Non-streaming call for tool-use conversations; returns the SDK message
  # (content blocks + stop_reason).
  def converse(request)
    sdk.messages.create(**request)
  rescue Anthropic::Errors::APIError => e
    raise Error, "Anthropic API error: #{e.message}"
  end

  private

  def sdk
    @sdk ||= begin
      key = Setting.instance.anthropic_api_key
      raise MissingKey, "No Anthropic API key configured — add one under GM Settings" if key.blank?

      Anthropic::Client.new(api_key: key)
    end
  end
end
