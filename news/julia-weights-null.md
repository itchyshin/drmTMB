* `engine = "julia"` now treats a supplied `weights = NULL` (the formal default) as no weights instead of refusing it with "does not support weights". Any non-NULL `weights` is still refused (#1450).
