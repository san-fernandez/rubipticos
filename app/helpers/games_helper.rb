# frozen_string_literal: true

# Lógica de presentación de la partida (las vistas solo imprimen).
module GamesHelper
  HINT_LABELS = {
    type: "Tipo", definitions: "Definición",
    indicators_and_material: "Indicador y material", help: "Ayuda"
  }.freeze

  # Clases de Bootstrap para cada parte resaltada del enunciado (amarillo,
  # celeste y verde, como dice la lista de pistas). text-bg-* usa el color pleno,
  # igual en tema claro y oscuro, y elige el color del texto para que se lea.
  # Los bg-*-subtle se oscurecían en el tema oscuro y casi no se distinguían.
  MARK_CLASSES = {
    definition: "text-bg-warning", indicator: "text-bg-info", material: "text-bg-success"
  }.freeze

  # Mismo formato que el cronómetro: 247 => "4:07"; desde la hora, 3847 => "1:04:07".
  def format_seconds(seconds)
    hours, rest = seconds.divmod(3600)
    minutes, secs = rest.divmod(60)
    return format("%d:%02d", minutes, secs) if hours.zero?

    format("%d:%02d:%02d", hours, minutes, secs)
  end

  def hint_label(hint) = HINT_LABELS.fetch(hint)

  # Una partida rendida terminó por el botón o por agotar los intentos.
  def surrendered_title(game)
    game.attempts_left.zero? ? "Se terminaron los intentos" : "Te rendiste"
  end

  # "Pedir pista 2: definición (resta puntos)"
  def next_hint_button_label(game)
    "Pedir pista #{game.hints_used + 1}: #{hint_label(game.next_hint).downcase} (resta puntos)"
  end

  # Lo que dice cada pista ya pagada en la lista de pistas.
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
    when :help then cryptic.help
    end
  end

  # El enunciado con las partes que ya reveló cada pista pagada.
  def highlighted_statement(game)
    highlight(game.cryptic.statement, statement_marks(game))
  end

  # Marca fragmentos de un texto con <mark>, sin html_safe ni raw:
  # el texto suelto lo escapa Rails y tag.mark escapa lo de adentro.
  # marks: [[fragmento, clase_css], ...] en orden de prioridad.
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

  # Primero las definiciones (pista 2); después indicador y material (pista 3).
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

  # Ubica cada fragmento en el texto ORIGINAL: primera aparición que no pise
  # una ya marcada (en «Calcio y hierro para el desayuno porteño», la «y» del
  # indicador es la de «Calcio y», no la de «desayuno»). Devuelve
  # [[inicio, fin, clase], ...] ordenado por posición.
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
