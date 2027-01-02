;; -*- lexical-binding: t; mode: emacs-lisp -*-
(setq trusted-content :all)

;; Simple package manager
;;
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(defvar pkg/fresh nil)
(defun pkg/update ()
  (when (not pkg/fresh)
    (setq pkg/fresh t)
    (package-refresh-contents)))
(defun pkg/_require (pkg)
  (when (not (package-installed-p pkg))
    (pkg/update)
    (package-install pkg))
  (require pkg))
(defun pkg/require (&rest pkgs)
  (dolist (pkg pkgs)
    (pkg/_require pkg)))

;; Files
;;
;; Put changes done from the editor into a separate file
(setq custom-file "~/.emacs.d/custom.el")
(load custom-file 'noerror)
;; Various credentials
(setq auth-sources '("~/.authinfo"))
;; Backups, auto-saves, locks
;;
;; Put backups and auto-saves in ~/emacs.d and lock files - in /tmp.
(setq user-backup-dir (concat user-emacs-directory ".backups"))
(setq backup-directory-alist `((".*" . ,(expand-file-name user-backup-dir))))
(setq backup-by-copying t)
(setq auto-save-file-name-transforms
      `((".*" ,(expand-file-name user-backup-dir t))))
(setq lock-file-name-transforms '(("\\`/.*/\\([^/]+\\)\\'" "/tmp/\\1" t)))

;; Manipulating the files
;;
;; Writing (saving) files/regions
(defun manip/write-dwim ()
  "If the region is active - write-region, otherwise - (ido-)write-file."
  (interactive)
  (if mark-active
      ;; call-interactive to preserve prompting for a filename and don't need to
      ;; explicitly specify region boundaries.
      (call-interactively #'write-region)
    (ido-write-file)))
(global-set-key (kbd "C-x C-w") #'manip/write-dwim)

;; Unsetting default keybindings
;;
(global-unset-key (kbd "C-x m"))	; By default it's used for compose-mail
(global-unset-key (kbd "C-x C-n"))	; By default it's used for set-goal-column

;; Appearance
;;
;; Remove bells and whistles
(setq inhibit-startup-screen t)
(menu-bar-mode 0)
(tool-bar-mode 0)
(scroll-bar-mode 0)
(blink-cursor-mode 0)
;; Theme
;;
(pkg/require 'gruber-darker-theme)
(load-theme 'gruber-darker t)
;; (gruber-darker special): make a fringe the same color as the current line
;; number so that it's easier to notice it.
(set-face-attribute 'fringe
		    nil
		    :foreground (face-foreground 'line-number-current-line))
;; It's, for instance, used to highlight corresponding ASCII characters in hexl-mode.
(set-face-attribute 'highlight nil
		    :background "#96a6c8"
		    :foreground "#181818"
		    :weight 'bold)
;; Font
;;
(defun font/set ()
  (interactive)
  (set-frame-font
   "-*-terminus-bold-normal-normal-*-18-*-*-*-*-*-iso10646-1"
   nil t))
(add-hook 'emacs-startup-hook #'font/set)
(defun font/scale-max ()
  "Scales font size to the de-facto maximum value (for my Terminus font)."
  (interactive)
  (text-scale-set 3))
(defun font/scale-buffers-initially (patterns)
  (when (and
	 (seq-some
	  (lambda (pattern)
	    (or (string-match-p pattern (buffer-name))
		(and buffer-file-name
		     (string-match-p pattern buffer-file-name))))
	  patterns)
	 (not (local-variable-p 'font-scale-initialized)))
    (setq-local font-scale-initialized t)
    (font/scale-max)))
(add-hook 'after-change-major-mode-hook
	  #'(lambda ()
	      (font/scale-buffers-initially (list temp/buffer-name
						  git-commit-filename-regexp))))
;; Line numbers
;;
;; 'visual is the same as 'relative, but counts visual screen rows - it's more
;; practical for jumping around.
(setq-default display-line-numbers 'visual)
;; Battery
;;
(defun battery/acpiconf-func ()
  (let* ((acpi-out (split-string
		    (replace-regexp-in-string
		     "\t" " " (replace-regexp-in-string
			       ".*:\t+"
			       ""
			       (battery--call-process-to-string
				"acpiconf"
				"-i0")))
		    "\n" t))
	 (battery-life (replace-regexp-in-string "%" "" (nth 18 acpi-out)))
	 (battery-time-raw (nth 19 acpi-out))
	 (battery-time (if (string= battery-time-raw "unknown")
			   ""
			 battery-time-raw)))
    (list (cons ?p battery-life)
	  (cons ?t battery-time))))
(setq-default battery-status-function #'battery/acpiconf-func)
;; <Battery percentage>~<remaining time, if known>
(setq-default battery-mode-line-format "%p~%t")
;; It starts a timer that periodically (60 seconds by default) updates
;; battery-mode-line-string, so that it can be used in modeline.
(display-battery-mode)
;; Mode line
;;
;; Without that the last character of right-aligned screen goes off the screen.
(setq mode-line-right-align-edge 'right-fringe)
(setq-default mode-line-format
	      ;; Writable and read-only indicators
	      '((:eval mode-line-modified)
		" "
		;; A buffer name with it's major mode
		"%b"
		" "
		(:eval (format-mode-line mode-name))
		(:eval (img/dimensions-modeline))
		;; The current version control system state (branch, for Git)
		(vc-mode vc-mode)
		;; Display the line[s] the buffer is narrowed to (if it is)
		(:eval
		 (when (buffer-narrowed-p)
		   (let* ((narrow-start (line-number-at-pos (point-min) t))
			 (narrow-end (line-number-at-pos (max (point-min) (1- (point-max))) t))
			 (format-str (if (= narrow-start narrow-end)
					 " <%d>"
				       " <%d, %d>"))
			 (format-args (if (= narrow-start narrow-end)
				   (list narrow-start)
				 (list narrow-start narrow-end))))
		     (apply #'format format-str format-args))))
		;; Align everything below to the right edge
		mode-line-format-right-align
		battery-mode-line-string
		" "
		;; Current date and time.
		;; Date is in the format <hours in local time>(<hours in UTC>):<minutes>
		(:eval
		 (let ((now (current-time)))
		   (concat
		    (propertize
		     (format-time-string "%a %b %d ")
		     'face `(:foreground
			     ;; Make date the same color as function name.
			     ,(face-foreground 'font-lock-function-name-face nil t)))
		    (propertize
		     (format "%s(%s):%s"
			     (format-time-string "%H")
			     (format-time-string "%H" now 10800)
			     (format-time-string "%M"))
		     'face `(:foreground
			     ;; Make clock the same color as keyword name (e.g. const).
			     ,(face-foreground 'font-lock-keyword-face nil t))))))
		))
;; vc-mode is not very customizable (I confirmed it by looking into sources),
;; so it's just a hacky way to strip the VC backend name (I use nothing but Git)
;; from it.
(setcdr (assq 'vc-mode mode-line-format)
	'((:eval (replace-regexp-in-string "^ Git[\@\:\-]" " " vc-mode))))
;; To make the date and time accurate, update the modeline every second.
(run-with-timer 0 1 #'force-mode-line-update t)

;; Text appearance
;;
;; whitespace-mode
(setq whitespace-style '(face spaces tabs trailing tab-mark space-mark
			      indentation space-after-tab))
(global-whitespace-mode 1)
(global-set-key (kbd "C-c w s") #'whitespace-mode)
;; Highlighting text anchors like XXX, TODO, KLUDGE and so on.
;;
(defface face/text-anchor-urgent
  '((t (:foreground "white"
		    :background "red"
		    :weight bold)))
  "Face for urgent text anchors like XXX, TODO and so on.")
(defface face/text-anchor-info
  '((t (:foreground "black"
		    :background "orange"
		    :weight bold)))
  "Face for info text anchors like NOTE, KLUDGE and so on.")
(defvar vis/hl-text-anchors
  '(("\\<\\(XXX\\|TODO\\|FIXME\\|BUG\\|DBG\\)\\>" 1 'face/text-anchor-urgent prepend)
    ("\\<\\(NOTE\\|HACK\\|KLUDGE\\|WARN\\)\\>" 1 'face/text-anchor-info prepend)))
(define-minor-mode vis/hl-text-anchors-local-mode
  "Highlight text anchors like XXX, TODO, KLUDGE and so on in the buffer."
  :global t
  (if vis/hl-text-anchors-local-mode
      (font-lock-add-keywords nil vis/hl-text-anchors 'append)
    (font-lock-remove-keywords nil vis/hl-text-anchors 'append))
  (when (bound-and-true-p font-lock-mode)
    (if (fboundp 'font-lock-flush)
	(font-lock-flush)
      (with-no-warnings (font-lock-fontify-buffer)))))
(defvar vis/hl-text-anchors-exclude-modes '(shell-mode dired-mode))
(add-hook 'after-change-major-mode-hook #'(lambda ()
					    (unless (memq major-mode vis/hl-text-anchors-exclude-modes)
					      (vis/hl-text-anchors-local-mode))))
;; Rainbow mode (display colors by their names or codes)
(pkg/require 'rainbow-mode)
(add-hook 'prog-mode-hook #'rainbow-mode)

;; Text style
;;
;; Indentation
(setq style/tab-width 8)
(setq-default indent-tabs-mode t)
(setq-default tab-width style/tab-width)
(setq style/indent-offset 8)
(setq style/second-indent-offset 4)
(setq-default standard-indent style/indent-offset)
(defun style/setup-indent ()
  (interactive)
  (setq-local indent-tabs-mode t)
  (setq-local tab-width style/tab-width))
;; If the region is indented with whitespaces (not tabs), but the indentation
;; itself is technically correct, just indent-region won't change spaces to tabs.
;; The simple solution for this is to forcefully remove existing indentation and
;; then indent-region.
(defun style/indent-region (start end)
  "Remove all current indentation and re-indent again to make sure the indentation is proper."
  (interactive "r")
  (if (derived-mode-p 'fundamental-mode)
      (message "Indentation is not supported in fundamental-mode")
    (indent-rigidly start end -100)
    (indent-region start end)))
(global-set-key (kbd "C-M-\\") #'style/indent-region)
;; Auto line wrapping
;;
(auto-fill-mode 0)
(add-hook 'prog-mode-hook #'display-fill-column-indicator-mode)
(setq-default fill-column 80)
(global-set-key (kbd "C-c f p") #'fill-paragraph)
(setq require-final-newline t)
;; Whitespace cleanup
;;
;; If delete-trailing-whitespace should also delete trailing lines.
(setq delete-trailing-lines t)
(defun style/whitespace-cleanup ()
  (interactive)
  (delete-trailing-whitespace)
  (whitespace-cleanup))

;; Navigation
;;
;; dired
(require 'dired)
(require 'wdired)
(pkg/require 'dired-preview)
(setq dired-mode t)
(setq dired-kill-when-opening-new-dired-buffer t)
(setq dired-listing-switches "-lah")
(global-set-key (kbd "C-x C-d") #'dired)
(setq dired-create-destination-dirs "always")
(setq dired-create-destination-dirs-on-trailing-dirsep t)
(define-key dired-mode-map (kbd "b") #'dired-up-directory)
(define-key dired-mode-map (kbd "V") #'dired-preview-mode)
(setq dired-create-empty-file-in-current-directory t)
(define-key dired-mode-map (kbd "_") #'dired-create-empty-file)
(setq wdired-allow-to-change-permissions t)
;; Window management
;;
(defun win/func-other (func)
  "Execute the function in other window."
  (other-window-prefix)
  (funcall func))
;; Otherwise window is always considered unsuitable for vertical split (its
;; height is less than 80, which is a default value for this variable) and
;; setting the split-window-preferred-direction will anyway result in the
;; horizontal split.
(setq split-height-threshold 30)
(setq split-window-preferred-direction 'vertical)
(defun win/display-buffer-use-some-window-dwim (buffer alist)
  "If the buffer's major mode, or the mode cdr from alist matches is derived
from the major mode of the current buffer, display the buffer in the same
window; otherwise - display the buffer in some already existing window.
Intended for use in display-buffer-alist."
  (if (or (derived-mode-p (alist-get 'mode alist))
	  (derived-mode-p (buffer-local-value 'major-mode buffer)))
      (display-buffer-same-window buffer (cons '(inhibit-same-window . nil) alist))
    (display-buffer-use-some-window buffer (cons '(inhibit-same-window . t) alist))))
;; Rotating the windows
;;
(global-set-key (kbd "C-x w r") #'rotate-windows)
;; Resizing the windows
;;
(global-set-key (kbd "S-M-<left>") #'shrink-window-horizontally)
(global-set-key (kbd "S-M-<right>") #'enlarge-window-horizontally)
(global-set-key (kbd "S-M-<down>") #'shrink-window)
(global-set-key (kbd "S-M-<up>") #'enlarge-window)
;; Scrolling
;;
;; By default the highlighted search results are unhighlighted on scroll.
(setq isearch-allow-scroll t)
;; Custom scrolling steps
(setq scroll/step-size 12)
(defun scroll/func-by-step-size (func)
  (funcall func scroll/step-size))
(defun scroll/up ()
  (interactive)
  (scroll/func-by-step-size #'scroll-up))
(defun scroll/down ()
  (interactive)
  (scroll/func-by-step-size #'scroll-down))
(defun scroll/up-other-window ()
  (interactive)
  (scroll/func-by-step-size #'scroll-other-window))
(defun scroll/down-other-window ()
  (interactive)
  (scroll/func-by-step-size #'scroll-other-window-down))
(global-set-key (kbd "C-v") #'scroll/up)
(global-set-key (kbd "M-v") #'scroll/down)
(global-set-key (kbd "C-=") #'scroll/up-other-window)
(global-set-key (kbd "M-=") #'scroll/down-other-window)
;; Regions
;;
(defun region/whole-buffer-selected-p ()
  "If the active region covers the entire buffer."
  (and (region-active-p)
       (= (region-beginning) (point-min))
       (= (region-end) (point-max))))
(global-set-key (kbd "C-M-=") #'count-words-region)
;; expand-region
;;
(pkg/require 'expand-region)
(global-set-key (kbd "C-M-SPC") #'er/expand-region)
(global-set-key (kbd "M-SPC") #'er/contract-region)
;; Narrowing
;;
(put 'narrow-to-region 'disabled nil)
(defun narrow/narrow-widen-dwim ()
  "Narrow to the active region or widen."
  (interactive)
  (if (and (region-active-p)
	   (not (region/whole-buffer-selected-p)))
      (narrow-to-region (region-beginning) (region-end))
    (widen)))
(global-set-key (kbd "C-x n") #'narrow/narrow-widen-dwim)
;; Undo/redo
;;
(pkg/require 'undo-tree)
(global-undo-tree-mode 1)
(setq undo-tree-enable-undo-in-region t)
(setq undo-tree-history-directory-alist
      `(("." . ,(concat user-emacs-directory ".undo-tree"))))
(global-set-key (kbd "C-M-/") #'undo-tree-redo)
;; Buffer information
;;
(global-set-key (kbd "C-c i") #'count-words)
;; Saving position
;;
(save-place-mode 1)
(pkg/require 'recentf)
(recentf-mode 1)

;; Searching
;;
;; ido mode
(require 'ido)
(pkg/require 'ido-completing-read+)
(ido-mode t)
(ido-everywhere t)
(ido-ubiquitous-mode t)
(setq ido-enable-flex-matching t)
;; ido-like search ceases to work when there are too many items to display
;; (30000 by default).  Without increasing maximum allowed limit, `M-x man`, for
;; instance does not display results in ido-like fashion and prints a message:
;; "ido-completing-read+: Falling back to ‘completing-read-default’ because there
;; are more than 30000 items in COLLECTION (see `ido-cr+-max-items').".
(setq ido-cr+-max-items 70000)
;; smex (ido mode for M-x)
;;
(pkg/require 'smex)
(global-set-key (kbd "M-x") #'smex)
(global-set-key (kbd "M-X") #'smex-major-mode-commands)
;; imenu
;;
(global-set-key (kbd "M-i") #'(lambda ()
				(interactive)
				(if current-prefix-arg
				    (helm-imenu-in-all-buffers)
				  (helm-imenu))))
;; projectile
;;
(pkg/require 'projectile)
(pkg/require 'helm-projectile)
(global-set-key (kbd "C-c p r") #'helm-projectile-recentf)
;; which-key-mode
(require 'which-key)
(which-key-mode)
;; helm (incremental searching in files)
;;
(pkg/require 'helm)
(setq helm-follow-mode-persistent t)
(global-set-key (kbd "C-x f") #'helm-do-grep-ag)
(global-set-key (kbd "C-x C-x") #'helm-resume)
(defun helm/search-paths (&optional paths)
  "Search matches in specified paths."
  (interactive)
  (let ((default-directory "/")
	(helm-ff-default-directory default-directory)
	(helm-grep-ag-command
	 (replace-regexp-in-string
	  "%s\\s-*$"
	  (or paths
	      (let ((input (read-from-minibuffer "Paths to search: ")))
		(if (string-empty-p input) default-directory input)))
	  helm-grep-ag-command)))
    (helm-grep-ag-1 default-directory nil)))
(defvar helm/headers-dirs "/usr/include /usr/local/include")
(defun helm/search-headers ()
  "Search through C header files."
  (interactive)
  (helm/search-paths helm/headers-dirs))
(global-set-key (kbd "M-h") #'(lambda ()
				(interactive)
				(if current-prefix-arg
				    (helm/search-paths)
				  (helm/search-headers))))
;; Searching the things at point
;;
;; Swap two default keybindings: `thing` searches for the all substring matches,
;; `symbol` - for the exact word match.  I need the first one more often, so put
;; it in a handier binding.
(global-set-key (kbd "M-s .") #'isearch-forward-thing-at-point)
(global-set-key (kbd "M-s M-.") #'isearch-forward-symbol-at-point)

;; Text editing
;;
(global-subword-mode 1)
(add-hook 'after-change-major-mode-hook
	  #'(lambda()
	      (local-set-key (kbd "DEL") #'delete-backward-char)))
(global-set-key (kbd "C-M-;") #'comment-dwim)
(global-set-key (kbd "C-<return>") #'default-indent-new-line)
(global-set-key (kbd "M-u") #'upcase-dwim)
(global-set-key (kbd "M-l") #'downcase-dwim)
(global-unset-key (kbd "C-x C-u"))	; By default it's used for upcase-region
(global-unset-key (kbd "C-x C-l"))	; By default it's used for downcase-region
(defun ed/comment-lines (&optional pattern)
  "Comment out lines matching pattern (or XXX by default)."
  (interactive)
  (let* ((default-pattern "XXX")
	 (pattern
	  (or pattern
	      (let ((input
		     (read-from-minibuffer
		      (format "Patterns to comment [%s]: "
			      default-pattern))))
		(if (string-empty-p input)
		    default-pattern
		  input))))
	 (count 0)
	 (beg (copy-marker
	       (if (use-region-p) (region-beginning) (point-min))))
	 (end (copy-marker
	       (if (use-region-p) (region-end) (point-max))
	       t)))
    (unwind-protect
	(save-mark-and-excursion
	  (atomic-change-group
	    (unless (eq buffer-undo-list t)
	      (push (point) buffer-undo-list))
	    (goto-char beg)
	    (while (re-search-forward pattern end t)
	      (setq count (1+ count))
	      (comment-region (line-beginning-position)
			      (line-end-position))))
	  (set-marker beg nil)
	  (set-marker end nil))
      (if (= count 0)
	  (message "No matches found for: %s" pattern)
	(message "Commented %d line%s matching: %s"
		 count
		 (if (= count 1) "" "s")
		 pattern)))))
(defun ed/flush-lines (&optional pattern)
  "Flush lines matching pattern (or XXX by default)."
  (interactive)
  (let* ((default-pattern "XXX")
	 (pattern (or pattern
		      (let ((input (read-from-minibuffer
				    (format "Patterns to flush [%s]: " default-pattern))))
			(if (string-empty-p input)
			    default-pattern
			  input))))
	 (beg (if (use-region-p) (region-beginning) (point-min)))
	 (end (if (use-region-p) (region-end) (point-max))))
    (save-mark-and-excursion
      (atomic-change-group
	(unless (eq buffer-undo-list t)
	  (push (point) buffer-undo-list))
	(goto-char beg)
	(redisplay)
	(flush-lines pattern beg end)))))
(global-set-key (kbd "M-\\") #'(lambda ()
				 (interactive)
				 (if current-prefix-arg
				     (ed/flush-lines)
				   (ed/comment-lines))))

;; Helpers
;;
(defun ed/check-empty-line ()
  (= (line-beginning-position) (line-end-position)))
(defun ed/delete-if-empty-line ()
  (when (and (ed/check-empty-line)
	     (not (eobp)))
    (delete-char 1)))
(defun ed/delete-empty-line-after-function (func)
  (funcall func)
  (ed/delete-if-empty-line))
(defun ed/indent-after-function (func)
  (let ((start (point)))
    (funcall func)
    (style/indent-region start (point))))
;; Duplicating the line
;;
(defun ed/duplicate-current-line ()
  "Duplicate the current line to the bottom"
  (interactive)
  (let ((column (- (point) (point-at-bol)))
	(line (let ((s (thing-at-point 'line t)))
		(if s (string-remove-suffix "\n" s) ""))))
    (move-end-of-line 1)
    (newline)
    (insert line)
    (move-beginning-of-line 1)
    (forward-char column)))
(global-set-key (kbd "M-,") #'ed/duplicate-current-line)
;; Joining the lines
;;
(defun ed/join-lines ()
  "Join all bottom lines with the current one."
  (interactive)
  (next-line)
  (delete-indentation))
(global-set-key (kbd "M-j") #'ed/join-lines)
;; Killing
;;
(defun ed/kill-whole-visual-line ()
  "Kill the whole visual line."
  (interactive)
  (if (ed/check-empty-line)
      (delete-char 1)
      (beginning-of-visual-line)
      (ed/delete-empty-line-after-function #'kill-visual-line)))
(global-set-key (kbd "C-k") #'ed/kill-whole-visual-line)
(global-set-key (kbd "M-k") #'kill-visual-line)
(defun ed/kill-whole-region (start end)
  "Kill the whole region: if the simple killing leaves an empty line - kill it."
  (interactive "r")
  (ed/delete-empty-line-after-function
   #'(lambda ()
       (kill-region start end))))
(global-set-key (kbd "C-w") #'ed/kill-whole-region)
;; Kill-ring
;;
(defun ed/kill-ring-save-dwim ()
  "Save the region (if it's active) or a line into the kill ring."
  (interactive)
  (kill-ring-save
   (line-beginning-position)
   (line-end-position)
   (if mark-active
       (list (region-beginning) (region-end))
     nil)))
(global-set-key (kbd "M-w") #'ed/kill-ring-save-dwim)
;; Yanking
;;
(defun ed/yank-no-newline ()
  "Yank without trailing newline."
  (interactive)
  (ed/delete-empty-line-after-function #'yank))
(defun ed/yank-indent ()
  "Indent the yanked region immediately after yanking.  It allows to copy a
hunk from one indentaion level, paste it into another indentation level and
don't have the formatting messed up."
  (interactive)
  (ed/indent-after-function #'ed/yank-no-newline))
(global-set-key (kbd "C-y") #'ed/yank-indent)
(defun ed/yank-pop-no-newline ()
  (interactive)
  (ed/delete-empty-line-after-function #'yank-pop))
(defun ed/yank-pop-indent ()
  (interactive)
  (ed/indent-after-function #'ed/yank-pop-no-newline))
(global-set-key (kbd "M-y") #'ed/yank-pop-indent)
;; Autocompletion
;;
(pkg/require 'company)
(global-company-mode t)
(setq company-idle-delay nil)
(setq company-frontends
      '(company-pseudo-tooltip-unless-just-one-frontend))
(global-set-key (kbd "M-n") #'company-complete)
;; Snippets
;;
;; yasnippet
(pkg/require 'yasnippet)
(setq yas-snippet-dirs '("~/.emacs.snippets"))
;; Allow nested snippets
(setq yas-triggers-in-field t)
(yas-global-mode 1)
;; multiple-cursors
;;
(pkg/require 'multiple-cursors)
(define-key mc/keymap (kbd "<return>") nil)
(global-set-key (kbd "C-M-<return>") #'mc/edit-lines)
(global-set-key (kbd "C-M-,") #'mc/mark-previous-like-this)
(global-set-key (kbd "C-M-.") #'mc/mark-next-like-this)

;; Major modes
;;
;; Org
(setq org-agenda-files '("~/var/agenda/todo.org"))
(setq org-refile-targets '((org-agenda-files :maxlevel . 9)))
(global-set-key (kbd "C-c a") #'org-agenda)
(setq org-archive-mark-done t)
(setq org-agenda-start-with-archives-mode t)
(setq org-insert-heading-respect-content t)
(setq org-log-done 'time)
(setq org-log-into-drawer t)
(setq org-todo-keywords
      '((sequence "TODO(t)" "WAIT(w!)" "|" "DONE(d!)")))
;; Treesitter setup
(setopt treesit-enabled-modes t)
(add-to-list 'major-mode-remap-alist '(c-mode))
(setq treesit-auto-install-grammar 'always)

;; Elisp
;;
(defun elisp/eval-and-replace ()
  "Replace the preceding sexp with its value."
  (interactive)
  (backward-kill-sexp)
  (condition-case nil
      (prin1 (eval (read (current-kill 0)))
	     (current-buffer))
    (error (message "Invalid expression")
	   (insert (current-kill 0)))))
;; Yes, I want to it be globally available, not only in Elisp buffers.
(keymap-set universal-argument-map "C-j" #'elisp/eval-and-replace)

;; C
;;
(require 'cc-mode)
(add-to-list 'major-mode-remap-alist '(c-mode))
(add-to-list 'major-mode-remap-alist '(c-or-c++-mode))
(defun c/style ()
  (style/setup-indent)
  (setq indent-tabs-mode t)
  (setq-local c-tab-always-indent nil)
  (c-set-style "bsd")
  ;; Use C-c C-s at points of source code so see which c-set-offset is in effect
  ;; for this situation.
  (c-set-offset 'arglist-close style/second-indent-offset)
  (c-set-offset 'arglist-cont-nonempty style/second-indent-offset)
  (c-set-offset 'defun-block-intro style/tab-width)
  (c-set-offset 'inclass style/tab-width)
  (c-set-offset 'knr-argdecl-intro style/tab-width)
  (c-set-offset 'knr-argdecl-intro style/tab-width)
  (c-set-offset 'statement-block-intro style/tab-width)
  (c-set-offset 'statement-case-intro style/tab-width)
  (c-set-offset 'substatement style/tab-width)
  (c-set-offset 'substatement-open style/indent-offset)
  (c-set-offset 'comment-intro 0)
  (c-set-offset 'label [0]))
(add-hook 'c-mode-hook #'c/style)
(defun c/switch-header-impl ()
  "Switch between C header and implementation (create if one doesn't exist)."
  (interactive)
  (if-let ((file buffer-file-name))
      (let* ((ext (downcase (or (file-name-extension file) "")))
	     (target-ext (pcase ext
			   ("h" "c")
			   ("c" "h"))))
	(if target-ext
	    (let ((target (concat (file-name-sans-extension file)
				  "." target-ext)))
	      (if (or (file-exists-p target)
		      (y-or-n-p (format "Create %s? " target)))
		  (find-file target)))
	  (message "Not a C source/header file: %s" file)))
    (message "Current buffer is not backed by a file")))
(define-key c-mode-map (kbd "M-o") #'c/switch-header-impl)
(define-key c++-mode-map (kbd "M-o") #'c/switch-header-impl)

;; sh
;;
(defun sh/style ()
  (style/setup-indent)
  (setq-local sh-basic-offset style/tab-width)
  (setq-local sh-indent-for-case-label 0)
  (setq-local sh-indent-for-case-alt '+)
  (setq-local sh-indent-for-continuation '*)
  (setq-local sh-basic-offset style/tab-width))
(defun sh/setup ()
  (setq sh-shell-file "/bin/sh")
  (sh/style))
(add-hook 'bash-ts-mode-hook #'sh/setup)

;; JSON
;;
(defun json/style ()
  (style/setup-indent)
  (setq-local json-ts-mode-indent-offset style/indent-offset))
(add-hook 'json-ts-mode-hook #'json/style)

;; JavaScript
;;
(defun js/style ()
  (style/setup-indent)
  (setq-local js-indent-level style/indent-offset))
(defun js/setup ()
  (js/style))
(add-hook 'js-ts-mode-hook #'js/setup)

;; TypeScript
;;
(add-hook 'typescript-ts-mode-hook #'eglot-ensure)
(defun ts/style ()
  (style/setup-indent)
  (setq-local typescript-ts-mode-indent-offset style/indent-offset)
  (setq-local typescript-ts-indent-offset style/indent-offset))
(defun ts/setup ()
  (ts/style))
(add-hook 'typescript-ts-mode-hook #'ts/setup)
(add-hook 'tsx-ts-mode-hook #'ts/setup)

;; Lua
;;
(add-hook 'lua-ts-mode-hook #'eglot-ensure)
(defun lua/setup ()
  ;; I don't know why exactly, but I feel like I don't want whitespace-mode when
  ;; I'm editing Lua code :)
  (whitespace-mode 0)
  (indent-tabs-mode -1))
(add-hook 'lua-ts-mode-hook #'lua/setup)

;; Markdown
;;
(custom-set-variables
 '(markdown-command "/usr/local/bin/pandoc"))

;; Magit
;;
(pkg/require 'magit 'magit-ido 'magit-gh 'magit-pre-commit 'forge)
(setq magit-copy-revision-abbreviated t)
(defun magit/style ()
  (setq-local fill-column 72))
(add-hook 'git-commit-mode-hook #'magit/style)
(define-key magit-status-mode-map (kbd "M-RET") #'forge-checkout-this-pullreq)
(add-to-list 'display-buffer-alist
	     '((derived-mode . magit-status-mode)
	       (display-buffer-full-frame)))
(custom-set-faces
 '(magit-diff-context-highlight ((t (:extend t
					     :background "#41434a"
					     :foreground "#dedede")))))
(defun magit/copy-commit-info-dwim ()
  "Copy information about focused commit ('%s (\"%s\")', short hash, subject line)."
  (interactive)
  (if-let ((commit
	    (or (magit-section-value-if '(commit module-commit))
		(and (derived-mode-p 'magit-revision-mode)
		     magit-buffer-revision))))
      (let ((value (magit-git-string
		    "log" "-n" "1"
		    "--pretty=%h (\"%s\")"
		    commit)))
	(kill-new (message "%s" value)))
    (call-interactively #'ed/kill-ring-save-dwim)))
(define-key magit-mode-map (kbd "M-w") #'magit/copy-commit-info-dwim)

;; Compilation
;;
(setq compilation-scroll-output nil)
(setq next-error-highlight 1.2)
(add-to-list 'display-buffer-alist
	     '((derived-mode . compilation-mode)
	       (win/display-buffer-use-some-window-dwim)
	       (mode . compilation-mode)))

;; Shell
;;
;; This is needed for bash(1) aliases to be available for {async-}shell-command.
(setenv "BASH_ENV" "~/.bashrc")
;; Prefix with C-u to create another shell buffer.
(global-set-key (kbd "C-c s s") #'shell)
(global-set-key (kbd "C-x 4 s s") #'(lambda ()
				      (interactive)
				      (win/func-other #'shell)))
(setq comint-scroll-to-bottom-on-input t)

;; Shell command
;;
(add-to-list 'display-buffer-alist
	     '((derived-mode . shell-command-mode)
	       nil
	       (post-command-select-window . t)))

;; Terminal
;;
(require 'term)
(defun term/bash (&optional dir)
  "Open terminal with bash(1) in the directory (or in the current directory)."
  (interactive)
  (let ((default-directory
	 (if (and dir (file-directory-p dir))
	     (expand-file-name dir)
	   default-directory)))
    (term "env bash")))
(defconst my/music-dir (expand-file-name "~/aud/mus"))
;; Open terminal in the music-directory (if exists).  If prefixed with C-u, open
;; in the current directory.
(global-set-key (kbd "C-c m") #'(lambda ()
				  (interactive)
				  (term/bash (unless current-prefix-arg my/music-dir))))
(global-set-key (kbd "C-x 4 m") #'(lambda ()
				    (interactive)
				    (win/func-other #'(lambda ()
							(interactive)
							(term/bash
							 (unless current-prefix-arg my/music-dir))))))
(define-key term-raw-map (kbd "C-c C-x") #'save-buffers-kill-terminal)

;; Occur
;;
(add-to-list 'display-buffer-alist
	     '((derived-mode . occur-mode)
	       nil
	       (post-command-select-window . t)))

;; Help
;;
(add-to-list 'display-buffer-alist
	     '((derived-mode . help-mode)
	       nil
	       (post-command-select-window . t)))

;; Man
;;
;; Major mode for man pages (Man-mode) is not set at the time the buffer
;; matching condition is evaluated, so we can't use derived-mode condition here
;; - can only match the buffer by the regexp.  That also means that we should
;; provide mode for win/display-buffer-use-some-window-dwim.
(add-to-list 'display-buffer-alist
	     '("\\*Man"
	       (win/display-buffer-use-some-window-dwim)
	       (mode . Man-mode)
	       (post-command-select-window . t)))

;; Image
;;
(defun img/dimensions-modeline ()
  "Return original image dimensions in pixels."
  (when (and (derived-mode-p 'image-mode)
	     buffer-file-name
	     (file-exists-p buffer-file-name))
    (let* ((image (create-image buffer-file-name))
	   (size (image-size image t)))
      (format " %d×%d" (car size) (cdr size)))))
;; Buffer menu
;;
(add-to-list 'display-buffer-alist
	     '((derived-mode . Buffer-menu-mode)
	       (win/display-buffer-use-some-window-dwim)
	       (post-command-select-window . t)))

;; Temp buffer
;;
(defvar temp/buffer-name "temp")
(defun temp/open ()
  "Switch to a temporary (*temp*) buffer."
  (interactive)
  (switch-to-buffer (format "*%s*" temp/buffer-name)))
(global-set-key (kbd "C-c i") #'temp/open)
(global-set-key (kbd "C-x 4 i") #'(lambda ()
				      (interactive)
				      (win/func-other #'temp/open)))
(setq initial-buffer-choice #'temp/open)

;; Minibuffer
;;
(defun minibuffer/focus ()
  "Focus minibuffer window."
  (interactive)
  (if (active-minibuffer-window)
      (select-window (active-minibuffer-window))
    (error "Minibuffer is not active")))
(global-set-key (kbd "M-m") #'minibuffer/focus)
(setq completions-format 'one-column)
(define-key minibuffer-local-completion-map (kbd "C-p") #'minibuffer-previous-completion)
(define-key minibuffer-local-completion-map (kbd "C-n") #'minibuffer-next-completion)
