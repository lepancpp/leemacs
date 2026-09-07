;;; pemacs-claude.el --- Claude Code CLI in an Emacs window  -*- lexical-binding: t; -*-

;;; Commentary:

;; Run the Claude Code CLI (`claude') inside Emacs, side by side with the
;; file you are editing:
;;
;;   C-c q   `pemacs-claude'         show the claude window (start it if
;;                                   needed) beside the current window and
;;                                   move point there.  C-u C-c q asks for
;;                                   extra arguments (e.g. --continue) and
;;                                   starts a fresh session.
;;   C-c Q   `pemacs-claude-toggle'  hide the claude window / show it again
;;
;; The CLI is started in the current project's root (project.el), falling
;; back to the directory of the current buffer.
;;
;; Terminal backend (`pemacs-claude-terminal'): `eat' or `vterm' are used
;; automatically when installed (M-x package-install RET eat RET), otherwise
;; the built-in `term' (same as `ansi-term') is used.  Inside the term window
;; everything you type goes to claude, including C-c (interrupt) and Meta
;; keys; C-x is the escape prefix, so C-x o / C-x b / C-x 1 keep working
;; (C-x C-x sends a literal C-x, C-x C-j switches to line mode, C-x C-k
;; back to char mode).  With eat use C-c C-c to send C-c.

;;; Code:

(require 'project)
(require 'term)

;; Optional backends, loaded on demand by `pemacs-claude--backend'.
(defvar vterm-shell)                    ; must stay special when let-bound
(declare-function eat-make "eat" (name program &optional startfile &rest switches))
(declare-function vterm "vterm" (&optional arg))

(defgroup pemacs-claude nil
  "Run the Claude Code CLI inside Emacs."
  :group 'tools
  :prefix "pemacs-claude-")

(defcustom pemacs-claude-program "claude"
  "Name or path of the Claude Code CLI executable."
  :type 'string)

(defcustom pemacs-claude-arguments nil
  "Extra command-line arguments always passed to `pemacs-claude-program'."
  :type '(repeat string))

(defcustom pemacs-claude-terminal 'auto
  "Terminal emulator used to run the CLI.
`auto' picks `eat' or `vterm' when available and the built-in `term'
otherwise."
  :type '(choice (const :tag "Automatic (eat > vterm > term)" auto)
                 (const eat) (const vterm) (const term)))

(defcustom pemacs-claude-window-side 'right
  "Which side of the selected window the claude window is placed on."
  :type '(choice (const right) (const left) (const below) (const above)))

(defcustom pemacs-claude-window-size 0.45
  "Size of the claude window as a fraction of the frame (width or height)."
  :type 'number)

(defconst pemacs-claude-buffer-name "*claude*"
  "Name of the buffer running the Claude Code CLI.")

(defun pemacs-claude--executable ()
  "Return the absolute path of the claude executable, or signal an error."
  (or (executable-find pemacs-claude-program)
      ;; GUI Emacs launched from a desktop session may not have ~/.local/bin
      ;; (where the CLI installer puts it) on PATH.
      (let ((p (expand-file-name (concat "~/.local/bin/" pemacs-claude-program))))
        (and (file-executable-p p) p))
      (user-error "Cannot find `%s'; install Claude Code CLI or set `pemacs-claude-program'"
                  pemacs-claude-program)))

(defun pemacs-claude--directory ()
  "Directory in which to start claude: project root, else `default-directory'."
  (let ((proj (project-current)))
    (if proj (project-root proj) default-directory)))

(defun pemacs-claude--backend ()
  "Return the terminal backend symbol to use, loading it if needed."
  (pcase pemacs-claude-terminal
    ('auto (cond ((require 'eat nil t) 'eat)
                 ((require 'vterm nil t) 'vterm)
                 (t 'term)))
    ('eat (require 'eat) 'eat)
    ('vterm (require 'vterm) 'vterm)
    (_ 'term)))

(defun pemacs-claude--live-p (buffer)
  "Non-nil if BUFFER is live and its process is still running."
  (and (buffer-live-p buffer)
       (let ((proc (get-buffer-process buffer)))
         (and proc (process-live-p proc)))))

(defun pemacs-claude--send-escape ()
  "Send a literal ESC to the terminal (Escape cancels/interrupts in claude)."
  (interactive)
  (term-send-raw-string "\e"))

(defvar pemacs-claude-term-mode-map
  (let ((map (make-sparse-keymap)))
    ;; In a GUI the Escape key arrives as the `escape' event.  term.el treats
    ;; ESC as a Meta prefix and waits for the next key; send it through at
    ;; once so Esc cancels in claude like in a real terminal.  (A minor-mode
    ;; map is used rather than replacing the local map, which term.el
    ;; compares against `term-raw-map' to tell char mode from line mode.)
    (define-key map [escape] #'pemacs-claude--send-escape)
    map)
  "Keymap of `pemacs-claude-term-mode'.")

(define-minor-mode pemacs-claude-term-mode
  "Minor mode for the claude `term' buffer (Escape passthrough)."
  :lighter "")

(defun pemacs-claude--tidy-buffer ()
  "Turn off editing minor modes that interfere with a terminal buffer.
Globalized modes (autopair, yasnippet, line numbers) are switched on after
the major mode is set, so this must run after the buffer is created; their
keymaps would otherwise shadow the terminal keys (e.g. RET, C-c)."
  (dolist (mode '(autopair-mode yas-minor-mode display-line-numbers-mode))
    (when (and (boundp mode) (symbol-value mode) (fboundp mode))
      (funcall mode -1))))

(defun pemacs-claude--start (directory args)
  "Start claude in DIRECTORY with ARGS and return its buffer."
  (let ((default-directory (file-name-as-directory directory))
        (program (pemacs-claude--executable))
        (name pemacs-claude-buffer-name)
        ;; Ink (the CLI's UI library) only enables 24-bit colour when
        ;; COLORTERM says so; term.el and eat both support it.
        (process-environment (cons "COLORTERM=truecolor" process-environment)))
    (let ((old (get-buffer name)))         ; leftover from a finished session
      (when old
        (let ((kill-buffer-query-functions nil))
          (kill-buffer old))))
    (let ((buffer
           (pcase (pemacs-claude--backend)
             ('eat
              ;; `eat-make' names the buffer *NAME*.
              (apply #'eat-make (substring name 1 -1) program nil args))
             ('vterm
              (let ((vterm-shell (mapconcat #'shell-quote-argument
                                            (cons program args) " ")))
                (save-window-excursion (vterm name))))
             (_
              (let ((buffer (apply #'term-ansi-make-term name program nil args)))
                (with-current-buffer buffer
                  (term-char-mode)
                  ;; Make C-x the (only) escape prefix, so C-x o / C-x b keep
                  ;; working while C-c goes straight to claude.  (`ansi-term'
                  ;; keeps C-c as a second prefix, which would swallow the
                  ;; interrupt key.)  This changes the shared `term-raw-map'.
                  (term-set-escape-char ?\C-x)
                  (pemacs-claude-term-mode 1))
                buffer)))))
      (with-current-buffer buffer
        (pemacs-claude--tidy-buffer))
      buffer)))

(defun pemacs-claude--display (buffer)
  "Show BUFFER beside the selected window and return its window."
  (let ((vertical (memq pemacs-claude-window-side '(above below))))
    (display-buffer
     buffer
     `((display-buffer-reuse-window display-buffer-in-direction)
       (direction . ,pemacs-claude-window-side)
       (,(if vertical 'window-height 'window-width) . ,pemacs-claude-window-size)
       (inhibit-same-window . t)))))

;;;###autoload
(defun pemacs-claude (&optional arg)
  "Show the Claude Code CLI beside the current window, starting it if needed.
With prefix ARG, ask for extra command-line arguments (for example
--continue or --resume) and start a fresh session."
  (interactive "P")
  (let ((buffer (get-buffer pemacs-claude-buffer-name))
        (args pemacs-claude-arguments))
    (when arg
      (setq args (split-string-and-unquote
                  (read-string "claude arguments: "
                               (combine-and-quote-strings pemacs-claude-arguments))))
      (when (pemacs-claude--live-p buffer)
        (unless (yes-or-no-p "A claude session is running; restart it? ")
          (user-error "Kept the running session"))
        (let ((kill-buffer-query-functions nil))
          (kill-buffer buffer))
        (setq buffer nil)))
    (unless (pemacs-claude--live-p buffer)
      (setq buffer (pemacs-claude--start (pemacs-claude--directory) args)))
    (select-window (pemacs-claude--display buffer))))

;;;###autoload
(defun pemacs-claude-toggle ()
  "Hide the claude window if it is visible, otherwise show (or start) it."
  (interactive)
  (let* ((buffer (get-buffer pemacs-claude-buffer-name))
         (window (and buffer (get-buffer-window buffer))))
    (if window
        (if (window-deletable-p window)
            (delete-window window)
          (quit-window nil window))
      (pemacs-claude))))

(global-set-key (kbd "C-c q") #'pemacs-claude)
(global-set-key (kbd "C-c Q") #'pemacs-claude-toggle)

(provide 'pemacs-claude)
;;; pemacs-claude.el ends here
