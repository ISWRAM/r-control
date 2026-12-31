/// Port de LegalValidationUtils.kt: validación de RFC (SAT), EIN/SSN (IRS),
/// códigos postales, teléfonos y correos, más formateadores de entrada.
enum FiscalCountry {
  mexico('México (SAT / CFDI 4.0)', 'RFC Fiscal (SAT)', 'XAXX010101000'),
  usa('Estados Unidos (IRS / Sales Tax)', 'EIN / Tax ID (IRS)', '12-3456789');

  const FiscalCountry(this.displayName, this.taxIdLabel, this.taxIdPlaceholder);
  final String displayName;
  final String taxIdLabel;
  final String taxIdPlaceholder;

  static FiscalCountry fromCode(String code) =>
      code == 'USA' ? FiscalCountry.usa : FiscalCountry.mexico;

  String get code => this == FiscalCountry.usa ? 'USA' : 'MEXICO';
}

class ValidationResult {
  const ValidationResult.valid()
      : isValid = true,
        errorMessage = null;
  const ValidationResult.invalid(this.errorMessage) : isValid = false;
  final bool isValid;
  final String? errorMessage;
}

class LegalValidation {
  static final _rfcMoral =
      RegExp(r'^[A-Z&Ñ]{3}[0-9]{2}(0[1-9]|1[0-2])(0[1-9]|[12][0-9]|3[01])[A-Z0-9]{3}$');
  static final _rfcFisica =
      RegExp(r'^[A-Z&Ñ]{4}[0-9]{2}(0[1-9]|1[0-2])(0[1-9]|[12][0-9]|3[01])[A-Z0-9]{3}$');
  static const rfcGenericoNacional = 'XAXX010101000';
  static const rfcGenericoExtranjero = 'XEXX010101000';

  static ValidationResult validateRfc(String rfcRaw) {
    final rfc = rfcRaw.trim().toUpperCase();
    if (rfc.isEmpty) {
      return const ValidationResult.invalid(
          'El RFC fiscal es obligatorio para facturación.');
    }
    if (rfc == rfcGenericoNacional || rfc == rfcGenericoExtranjero) {
      return const ValidationResult.valid();
    }
    if (rfc.length != 12 && rfc.length != 13) {
      return const ValidationResult.invalid(
          'El RFC debe contener 12 caracteres (personas morales) o 13 (personas físicas).');
    }
    if (rfc.length == 12 && !_rfcMoral.hasMatch(rfc)) {
      return const ValidationResult.invalid(
          'RFC de Persona Moral inválido. Debe tener 3 letras iniciales, fecha válida (AAMMDD) y homoclave.');
    }
    if (rfc.length == 13 && !_rfcFisica.hasMatch(rfc)) {
      return const ValidationResult.invalid(
          'RFC de Persona Física inválido. Debe tener 4 letras iniciales, fecha válida (AAMMDD) y homoclave.');
    }
    return const ValidationResult.valid();
  }

  static final _usEin = RegExp(r'^[0-9]{2}-?[0-9]{7}$');
  static final _usSsnItin = RegExp(r'^[0-9]{3}-?[0-9]{2}-?[0-9]{4}$');

  static ValidationResult validateUsTaxId(String taxIdRaw) {
    final taxId = taxIdRaw.trim();
    if (taxId.isEmpty) {
      return const ValidationResult.invalid(
          'El Tax ID / EIN de EE. UU. es obligatorio para facturación.');
    }
    final digits = taxId.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 9) {
      return const ValidationResult.invalid(
          'El EIN o SSN/ITIN de EE. UU. debe tener exactamente 9 dígitos (ej. 12-3456789).');
    }
    if (!_usEin.hasMatch(taxId) && !_usSsnItin.hasMatch(taxId)) {
      return const ValidationResult.invalid(
          'Formato inválido. Use EIN (XX-XXXXXXX) o SSN/ITIN (XXX-XX-XXXX).');
    }
    return const ValidationResult.valid();
  }

  static ValidationResult validateTaxId(String taxId, FiscalCountry country) =>
      country == FiscalCountry.mexico
          ? validateRfc(taxId)
          : validateUsTaxId(taxId);

  static final _mxPostal = RegExp(r'^[0-9]{5}$');
  static final _usZip = RegExp(r'^[0-9]{5}(-[0-9]{4})?$');

  static ValidationResult validatePostalCode(
      String postalCodeRaw, FiscalCountry country) {
    final code = postalCodeRaw.trim();
    if (code.isEmpty) return const ValidationResult.valid();
    if (country == FiscalCountry.mexico) {
      return _mxPostal.hasMatch(code)
          ? const ValidationResult.valid()
          : const ValidationResult.invalid(
              'El Código Postal en México debe tener exactamente 5 dígitos (CFDI 4.0).');
    }
    return _usZip.hasMatch(code)
        ? const ValidationResult.valid()
        : const ValidationResult.invalid(
            'El ZIP Code debe tener 5 dígitos (90210) o ZIP+4 (90210-1234).');
  }

  static ValidationResult validatePhoneNumber(String phoneRaw) {
    final digits = phoneRaw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const ValidationResult.valid();
    if (digits.length < 10) {
      return const ValidationResult.invalid(
          'El teléfono debe contener al menos 10 dígitos.');
    }
    if (digits.length > 15) {
      return const ValidationResult.invalid(
          'El teléfono no debe exceder 15 dígitos internacionales.');
    }
    return const ValidationResult.valid();
  }

  static final _email =
      RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');

  static ValidationResult validateEmail(String emailRaw) {
    final email = emailRaw.trim();
    if (email.isEmpty) return const ValidationResult.valid();
    return _email.hasMatch(email)
        ? const ValidationResult.valid()
        : const ValidationResult.invalid(
            'Formato de correo electrónico no válido (ej: contacto@empresa.com).');
  }

  static String formatTaxIdInput(String input, FiscalCountry country) {
    if (country == FiscalCountry.mexico) {
      final clean = input
          .toUpperCase()
          .replaceAll(RegExp(r"[^A-Z0-9&Ñ]"), '');
      return clean.length > 13 ? clean.substring(0, 13) : clean;
    }
    final digits = input.replaceAll(RegExp(r'\D'), '');
    final d = digits.length > 9 ? digits.substring(0, 9) : digits;
    return d.length > 2 ? '${d.substring(0, 2)}-${d.substring(2)}' : d;
  }
}
