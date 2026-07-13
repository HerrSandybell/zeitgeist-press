# Incrementally extracts completed story objects from a streaming JSON
# response, so the preview can render stories as they finish generating.
# Best-effort: if the stream never yields clean object boundaries, the
# caller still parses the full buffer at the end.
class StoryStreamScanner
  def initialize
    @buffer = +""
    @processed = 0
  end

  def feed(chunk)
    @buffer << chunk
    return unless block_given?

    complete_story_slices.each_with_index do |slice, index|
      next if index < @processed

      @processed = index + 1
      story = safe_parse(slice)
      yield story if story
    end
  end

  private

  def complete_story_slices
    start = @buffer =~ /"stories"\s*:\s*\[/
    return [] unless start

    slices = []
    opening = @buffer.index("[", start)
    depth = 0
    in_string = false
    escaped = false
    object_start = nil

    ((opening + 1)...@buffer.length).each do |i|
      char = @buffer[i]

      if in_string
        if escaped
          escaped = false
        elsif char == "\\"
          escaped = true
        elsif char == '"'
          in_string = false
        end
        next
      end

      case char
      when '"'
        in_string = true
      when "{"
        object_start = i if depth.zero?
        depth += 1
      when "}"
        depth -= 1
        if depth.zero? && object_start
          slices << @buffer[object_start..i]
          object_start = nil
        end
      when "]"
        break if depth.zero?
      end
    end

    slices
  end

  def safe_parse(slice)
    JSON.parse(slice)
  rescue JSON::ParserError
    nil
  end
end
