# LinkedIn Launch Assets

## Primary French post draft

Peut-on modéliser actuariellement les pertes liées aux interruptions
d'électricité pour les entreprises tunisiennes?

J'ai construit un projet de portefeuille actuariel autour de cette question à
partir des données World Bank Enterprise Surveys pour la Tunisie. La démarche
est volontairement prudente: estimation pondérée par vague, chaîne actuarielle
conditionnelle, validation groupée, scénarios de paiement explicites et limites
très visibles.

Exemple de résultat public-safe: dans la vague 2024,
le taux pondéré d'entreprises déclarant une coupure d'électricité est estimé à
35.5%. Les scénarios publiés restent
illustratifs: ils ne sont ni un tarif commercial, ni une preuve de faute, ni
une estimation d'indemnisation réelle.

Stack: R/targets pour l'architecture actuarielle, Python pour générer les
agrégats locaux depuis le fichier Stata WBES, Quarto, GitHub Actions et GitHub
Pages.

Independent portfolio study; not affiliated with STEG, the World Bank or an
insurer.

## Short English paragraph

This is an actuarial portfolio project on self-reported economic losses
associated with electricity interruptions for formal Tunisian businesses. It
uses restricted WBES microdata locally and publishes only disclosure-safe
aggregate artifacts. The goal is disciplined actuarial modelling, not a
commercial tariff or a compensation claim.
