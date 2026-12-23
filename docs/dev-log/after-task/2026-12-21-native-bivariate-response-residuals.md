# Native bivariate response residuals

## Scope

Revision `8d6a79929` adds response residuals to native Lognormal and
Student-t bivariate fits. It uses the fitted response mean and masks
missing responses before restoring the Lognormal observations to
response units. Pearson and quantile residuals retain their existing
unsupported boundary for these families.

## Evidence

The final installed package passed all 113 focused family assertions,
including complete and partially observed replies. The public method
passed two sentinel invariance checks. The paired fixture comparisons
with Julia tree `cc3784abe1e767a356273af4a44c4b8c7a13c46f` preserved
row alignment and identical masks. The largest observed-cell differences
were `5.212941e-12` for Lognormal and `1.900702e-13` for Student-t.

The missing-data article built locally. Its rendered section explains
the response units and missing cells. Its HTML SHA-256 is
`d6feeeab3b92ae149821929aeca9e0decb2d991ed9f3fda58e8eb6b3595889cc`.
Independent review checked the response scales, masking, help and
separate Julia bridge dispatch.

The live Julia bridge was outside the R family test run. Hosted
integration and site publication are pending.
