open Catala_runtime

module Tax = Impot_revenu
module Category = Tax.CategorieRevenuExceptionnelOuDiffere
module Annuity = Tax.CategorieRenteViagereOnereux
module Term = Tax.EcheanceRevenuExceptionnelOuDiffere
module Regime = Tax.RegimeRevenuExceptionnelOuDiffere

let annuity =
  Annuity.[|
    RenteViagereOnereuxMoins49Ans;
    RenteViagereOnereuxEntre50Et59Ans;
    RenteViagereOnereuxEntre60Et69Ans;
    RenteViagereOnereuxPlus70Ans;
  |]

let annuity_code = function
  | Annuity.RenteViagereOnereuxMoins49Ans -> 0
  | Annuity.RenteViagereOnereuxEntre50Et59Ans -> 1
  | Annuity.RenteViagereOnereuxEntre60Et69Ans -> 2
  | Annuity.RenteViagereOnereuxPlus70Ans -> 3

let categories =
  Category.[|
    TraitementsSalaires;
    RenteViagereOnereux annuity.(0);
    PensionsRetraitesRentes;
    BeneficesNonCommerciaux;
    MicroBeneficesNonCommerciaux;
    BeneficesIndustrielsCommerciaux;
    BeneficesIndustrielsCommerciauxLocationMeublees;
    MicroBeneficesIndustrielsCommerciauxMarchandises;
    MicroBeneficesIndustrielsCommerciauxServices;
    MicroBeneficesIndustrielsCommerciauxLocationsMeubleesGeneral;
    MicroBeneficesIndustrielsCommerciauxLocationsMeubleesHotesClassees;
    MicroBeneficesIndustrielsCommerciauxLocationsMeubleesRuralesSpeciales;
  |]

let category_code =
  let open Category in
  function
  | TraitementsSalaires -> 0
  | RenteViagereOnereux value -> (1 lsl 17) lor (annuity_code value lsl 5)
  | PensionsRetraitesRentes -> 2 lsl 17
  | BeneficesNonCommerciaux -> 3 lsl 17
  | MicroBeneficesNonCommerciaux -> 4 lsl 17
  | BeneficesIndustrielsCommerciaux -> 5 lsl 17
  | BeneficesIndustrielsCommerciauxLocationMeublees -> 6 lsl 17
  | MicroBeneficesIndustrielsCommerciauxMarchandises -> 7 lsl 17
  | MicroBeneficesIndustrielsCommerciauxServices -> 8 lsl 17
  | MicroBeneficesIndustrielsCommerciauxLocationsMeubleesGeneral -> 9 lsl 17
  | MicroBeneficesIndustrielsCommerciauxLocationsMeubleesHotesClassees -> 10 lsl 17
  | MicroBeneficesIndustrielsCommerciauxLocationsMeubleesRuralesSpeciales -> 11 lsl 17

let mix h v = h * 65521 + v

let () =
  let count = if Array.length Sys.argv > 1 then int_of_string Sys.argv.(1) else 10_000_000 in
  let rows_per_chunk = 65_536 in
  let data = Bytes.create (16 * rows_per_chunk) in
  let input = open_in_bin "../cases.bin" in
  let hash = ref 17 in
  let processed = ref 0 in
  while !processed < count do
    let rows = min rows_per_chunk (count - !processed) in
    really_input input data 0 (16 * rows);
    for i = 0 to rows - 1 do
      let offset = 16 * i in
      let u8 j = Bytes.get_uint8 data (offset + j) in
      let u16 j = Bytes.get_uint16_be data (offset + j) in
      let cents j =
        money_of_cents_integer
          (integer_of_int (Int32.to_int (Bytes.get_int32_be data (offset + j))))
      in
      let echeance =
        if u8 13 = 0 then Term.RevenuExceptionnel
        else Term.RevenuDiffereEcheanceNormale (integer_of_int (u16 10))
      in
      let categorie =
        let tag = u8 14 in
        if tag = 1 then Category.RenteViagereOnereux annuity.(u8 15)
        else categories.(tag)
      in
      let result =
        Tax.calcul_revenu_quotiente
          { revenu_in =
              { valeur = cents 0;
                regime = (if u8 12 = 0 then Regime.Article163_0_A else Regime.Article163_0_A_bis);
                echeance;
                categorie };
            deduction_in = cents 4;
            annee_revenus_in = integer_of_int (u16 8) }
      in
      let result = result.revenu_quotiente in
      let net = integer_to_int (money_to_cents result.valeur_nette) in
      let deduction = integer_to_int (money_to_cents result.deduction) in
      let coefficient = integer_to_int result.coefficient in
      hash := mix (mix (mix (mix !hash net) deduction) coefficient)
                  (category_code result.categorie)
    done;
    processed := !processed + rows
  done;
  close_in input;
  Printf.printf "rows=%d checksum=%016x\n" !processed !hash
