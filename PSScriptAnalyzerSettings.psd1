@{
    Severity     = 'Error', 'Warning'
    ExcludeRules = @(
        'PSUseShouldProcessForStateChangingFunctions', # internal functions, never typed by a person
        'PSUseSingularNouns',
        'PSAvoidUsingWriteHost',                       # the test and check scripts talk to a person
        'PSReviewUnusedParameter',                     # the entry script's parameters are read by its functions
        'PSAvoidUsingEmptyCatchBlock'                  # each one says why in a comment or is a best effort
    )
}
