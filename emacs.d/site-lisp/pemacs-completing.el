;;; pemacs-completing.el --- Autopair, yasnippet, and file templates -*- lexical-binding: t; -*-
;;; Small detailed stuff
(require 'cl-lib)
(require 'autopair)
(defvar pemacs-install-dir)

;; enable autopair globally except following modes
(autopair-global-mode)
(add-hook 'text-mode-hook (lambda () (setq autopair-dont-activate t)))
;; prevent the '{' (opening brace) character from being autopaired in
;; C++ comments, and autopair <> for C++ templates
(dolist (hook '(c++-mode-hook c++-ts-mode-hook))
  (add-hook hook
            (lambda ()
              (push ?{ (cl-getf autopair-dont-pair :comment))
              (push '(?< . ?>) (cl-getf autopair-extra-pairs :code)))))

;; work with triple quoting in python mode
(dolist (hook '(python-mode-hook python-ts-mode-hook))
  (add-hook hook
            (lambda ()
              (setq autopair-handle-action-fns
                    (list #'autopair-default-handle-action
                          #'autopair-python-triple-quote-action)))))
;; work with elisp '\''
(add-hook 'lisp-mode-hook
          (lambda ()
            (push ?' (cl-getf autopair-dont-pair :code))))

;;; YaSnippet for snips (modern yasnippet 0.14+ API)
(require 'yasnippet)
(require 'yasnippet-snippets)            ; modern community snippet collection
(setq yas-wrap-around-region t)
(yas-global-mode 1)                      ; personal snippets: ~/.emacs.d/snippets

;;; Auto-inserting for templates
(require 'autoinsert)

(setq auto-insert 'other)
(setq auto-insert-query nil)

(setq auto-insert-directory (concat pemacs-install-dir "data/templates/"))
(setq auto-insert-alist
      (append '(("\\.c$"   . ["template.c"   pemacs-template])
		("\\.cc$" .  ["template.cc"  pemacs-template])
		("\\.cpp$" . ["template.cpp" pemacs-template])
		("\\.h$"   . ["template.h"   pemacs-template])
		("\\.hpp$" . ["template.hpp" pemacs-template])
		("\\.mk$" .  ["template.mk"  pemacs-template]))
	      auto-insert-alist))

(defvar pemacs-template-replacement-alists
  '(("%file%"   . (lambda() (file-name-nondirectory (buffer-file-name))))
    ("%file-without-ext%" . (lambda() (file-name-sans-extension
				       (file-name-nondirectory (buffer-file-name)))))
    ("%include-guard%" . (lambda() (format "%s_H_"
					   (upcase (file-name-sans-extension
						    (file-name-nondirectory
						     (buffer-file-name)))))))
    ("%name%"   . user-full-name)
    ("%mail%"   . (lambda() (identity user-mail-address)))
    ("%cyear%"  . (lambda() (substring (current-time-string) -4)))))

(defun pemacs-template ()
  (time-stamp)
  (mapc (lambda (c)
          (goto-char (point-min))
          (let ((rep (funcall (cdr c))))
            (while (search-forward (car c) nil t)
              (replace-match rep t t))))
        pemacs-template-replacement-alists)
  (goto-char (point-max))
  (message "autoinsert done."))

;; insert header for new files only
(add-hook 'find-file-not-found-functions #'auto-insert)

(provide 'pemacs-completing)
