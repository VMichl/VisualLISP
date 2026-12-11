;IMG2OLE V1.0 - convert Image reference (external) to internal OLE object
; 2026, Vladimir Michl, www.cads.cz
;
; due to different representation, the image size and position can slightly differ
; supported image file formats: PNG, JPG/JPEG, BMP, GIF, TIFF

(vl-load-com)

(defun c:IMG2OLE ( / cmde acadObj docObj fname ent obj blCorner sizeX sizeY imageDef imgPath
                     minPt maxPt psfil p1 p2 curWidth scaleFactor imgName imgDef sent imgLay)

  (setq acadObj (vlax-get-acad-object))
  (setq docObj  (vla-get-activedocument acadObj))

  (setq ent (car (entsel "\nSelect attached Image (Raster Image): ")))
  
  (if (and ent (= (cdr (assoc 0 (entget ent))) "IMAGE"))
    (progn
      (setq obj (vlax-ename->vla-object ent))
      (setq imgName (vla-get-name obj))
      (setq imgLay (vla-get-layer obj))
      (vla-getboundingbox obj 'minPt 'maxPt)
      (setq blCorner (vlax-safearray->list minPt))

      (setq sizeX (abs (- (car (vlax-safearray->list maxPt)) (car blCorner)))) ; true size
      (setq sizeY (abs (- (cadr (vlax-safearray->list maxPt)) (cadr blCorner))))
      
      (setq imageDef (cdr (assoc 340 (entget ent)))) ; get Image Path
      (if imageDef
        (setq imgPath (cdr (assoc 1 (entget imageDef))))
        (setq imgPath "Path not found")
      )
      (princ "\n--- IMAGE INFO ---")
      (princ (strcat "\n-> Full path: " imgPath))
      (princ (strcat "\n-> Botom left corner (WCS): X=" (rtos (car blCorner) 2 4) " Y=" (rtos (cadr blCorner) 2 4)))
      (princ (strcat "\n-> Image size in DWG: Width=" (rtos sizeX 2 4) " x Height=" (rtos sizeY 2 4)))
      (princ "\n---------------------------")
    )
    (princ "\nSelected object is not a standard raster image!")
  )


(setq fname (strcat (getenv "TEMP") "\\img2ole.ps1"))
(setq psfil (open fname "w"))
(write-line "Add-Type -AssemblyName PresentationCore" psfil) ; PS code by AlanH
(write-line (strcat "$uri = [System.Uri]" (chr 34) imgPath (chr 34)) psfil)
(write-line "$bitmap = New-Object System.Windows.Media.Imaging.BitmapImage($uri)" psfil)
(write-line "[System.Windows.Clipboard]::SetImage($bitmap)" psfil)
(close psfil)

;(startapp (strcat "powershell.exe -executionpolicy bypass -File " "\"" fname "\""))
  (setq wshShell (vlax-create-object "WScript.Shell"))
  ;;  0 = Hidden  :vlax-true = Wait On Return: True
  (setq result (vlax-invoke-method wshShell "Run" 
       (strcat "powershell.exe -executionpolicy bypass -File " "\"" fname "\"") 0 :vlax-true))
  (vlax-release-object wshShell)

;start mods
(vla-startundomark docObj)
(setq cmde (getvar "CMDECHO"))(setvar "CMDECHO" 0)
(setq sent (entlast))
(command-s "_PASTECLIP" "_non" blCorner) ; paste as OLE
(setq ent (entlast))
  (if (and ent (= (cdr (assoc 0 (entget ent))) "OLE2FRAME"))
    (progn
      (setq obj (vlax-ename->vla-object ent))
      (vla-getboundingbox obj 'minPt 'maxPt)
      (setq p1 (vlax-safearray->list minPt))
      (setq p2 (vlax-safearray->list maxPt))
      (princ (strcat "\nOLE Min point: " (vl-prin1-to-string p1)))
      (princ (strcat "\nOLE Max point: " (vl-prin1-to-string p2)))

      ;(command "._RECTANGLE" "_non" p1 "_non" p2)

      (setq curWidth (abs (- (car p2) (car p1))))
      (setq scaleFactor (/ sizeX curWidth))

      (command-s "._SCALE" ent "" "_non" p1 scaleFactor)
      (command-s "._CHPROP" ent "" "_Lay" imgLay "")
      (if imgName (command-s "._-IMAGE" "_Detach" imgName)) ; detach original image
      (princ "\nImage reinserted as OLE (use _U to Undo).")
    ) ; else
    (progn
     (princ "\nPasted object was not an OLE object.")
     (if (/= ent sent)(entdel ent)) ; delete failed Paste
    )
  )

(setvar "CMDECHO" cmde)
(vla-endundomark docObj)
(princ)
)

(princ "\nCommand IMG2OLE loaded. 2026, V.Michl, www.cads.cz")
(princ)
