* With `engine = "julia"`, joint Gaussian `mi()` fits now drop unused factor
  levels after response filtering and, with `miss_control(response = "include")`,
  stop when a direct fixed-effect factor has a level with neither a measured
  response nor support from the relevant `mi()` imputation model. Ordinary fits
  still need the same preparation on measured rows, as in the missing-data
  vignette (#2279).