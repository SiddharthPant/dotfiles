; extends

; Parse tags together even when a Jinja expression splits an attribute or element.
((content) @injection.content
  (#set! injection.language "html")
  (#set! injection.combined))
