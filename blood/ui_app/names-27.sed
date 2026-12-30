# What the toolkit of 0.0.27 calls otherwise than that of 0.0.25. Put into the sources once every app builds with 0.0.27.
s/ui\.app\.Size/ui.Size/g
s/ui\.FieldSelection/ui.doc.Selection/g
s/ui\.dispatch_commit/ui.dispatch_enqueue/g
s/ui\.Alert {/ui.AppAlert {/g
s/change\.selection\.empty()/change.selection.is_empty()/g
