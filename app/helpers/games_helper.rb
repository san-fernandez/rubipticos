# frozen_string_literal: true

module GamesHelper
  HINT_LABELS = {
    type: "Tipo", definitions: "Definición",
    indicators_and_material: "Indicador y material", help: "Ayuda"
  }.freeze

  MARK_CLASSES = {
    definition: "text-bg-warning", indicator: "text-bg-info", material: "text-bg-success"
  }.freeze

  def format_seconds(seconds) = DisplayFormat.duration(seconds)

  def hint_label(hint) = HINT_LABELS.fetch(hint)

  def attempts_left_text(game)
    left = game.attempts_left
    left == 1 ? "Te queda 1 intento." : "Te quedan #{left} intentos."
  end

  def surrendered_title(game)
    game.attempts_left.zero? ? "Se terminaron los intentos" : "Te rendiste"
  end

  def next_hint_button_label(game)
    "Pedir pista #{game.hints_used + 1}: #{hint_label(game.next_hint).downcase} (resta puntos)"
  end

  def hint_text(game, hint)
    cryptic = game.cryptic
    case hint
    when :type then cryptic.type_label
    when :definitions then "resaltada en amarillo en el enunciado."
    when :indicators_and_material
      if cryptic.indicators.empty? && cryptic.material.empty?
        "no hay: en una doble definición las dos partes son definiciones."
      else
        "indicador en celeste y material en verde."
      end
    when :help then cryptic.help.presence || "este críptico no tiene una ayuda extra."
    end
  end

  def highlighted_statement(game)
    highlight(game.cryptic.statement, statement_marks(game))
  end

  def highlight(text, marks)
    pieces = []
    cursor = 0
    locate_marks(text, marks).each do |start, finish, css_class|
      pieces << text[cursor...start]
      pieces << tag.mark(text[start...finish], class: css_class)
      cursor = finish
    end
    pieces << text[cursor..]
    safe_join(pieces)
  end

  private

  def statement_marks(game)
    hints = game.unlocked_hints
    cryptic = game.cryptic
    marks = []
    marks += tagged(cryptic.definitions, :definition) if hints.include?(:definitions)
    if hints.include?(:indicators_and_material)
      marks += tagged(cryptic.indicators, :indicator) + tagged(cryptic.material, :material)
    end
    marks
  end

  def tagged(fragments, kind) = fragments.map { |fragment| [ fragment.to_s, MARK_CLASSES.fetch(kind) ] }

  def locate_marks(text, marks)
    marks.each_with_object([]) do |(fragment, css_class), ranges|
      start = free_position(text, fragment, ranges)
      ranges << [ start, start + fragment.length, css_class ] if start
    end.sort_by(&:first)
  end

  def free_position(text, fragment, ranges)
    return if fragment.empty?

    (0..(text.length - fragment.length)).find do |start|
      finish = start + fragment.length
      text[start...finish] == fragment && ranges.none? { |from, to, _| start < to && from < finish }
    end
  end
end
