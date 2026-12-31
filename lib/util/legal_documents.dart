/// Port de LegalDocuments.kt: textos legales (privacidad, términos, cookies,
/// tratamiento de datos) parametrizados por país, comercio y RFC.
enum LegalDocType {
  privacyNotice('Aviso de Privacidad Integral',
      'LFPDPPP (México) y CCPA / CPRA (Estados Unidos)', 'Privacidad'),
  termsAndConditions('Términos y Condiciones de Uso',
      'Licencia de software, responsabilidades y alcance del servicio', 'Términos'),
  cookiesPolicy('Política de Cookies y Almacenamiento',
      'Tokens de sesión, almacenamiento local y ausencia de rastreo publicitario', 'Cookies'),
  dataCollection('Recopilación y Tratamiento de Datos',
      'Inventario de datos recolectados, finalidades, derechos ARCO y no-venta', 'Datos');

  const LegalDocType(this.title, this.subtitle, this.shortName);
  final String title;
  final String subtitle;
  final String shortName;
}

class LegalDocuments {
  static String getContent(LegalDocType type, bool isMexico,
      String businessName, String businessTaxId) {
    final bizName =
        businessName.trim().isEmpty ? 'El Comercio / Establecimiento Comercial' : businessName;
    final taxId = businessTaxId.trim().isEmpty
        ? (isMexico ? 'XAXX010101000' : '12-3456789')
        : businessTaxId;
    return switch (type) {
      LegalDocType.privacyNotice => _privacyNotice(isMexico, bizName, taxId),
      LegalDocType.termsAndConditions => _terms(isMexico, bizName),
      LegalDocType.cookiesPolicy => _cookiesPolicy(),
      LegalDocType.dataCollection => _dataCollection(bizName),
    };
  }

  static String _privacyNotice(bool isMexico, String bizName, String taxId) =>
      isMexico
          ? '''
AVISO DE PRIVACIDAD INTEGRAL
En estricto apego a la Ley Federal de Protección de Datos Personales en Posesión de los Particulares (LFPDPPP), su Reglamento y los Lineamientos del Aviso de Privacidad emitidos por el INAI en los Estados Unidos Mexicanos.

1. IDENTIDAD Y DOMICILIO DEL RESPONSABLE
El establecimiento denominado "$bizName", con clave de Registro Federal de Contribuyentes (RFC) "$taxId", a través del sistema de Punto de Venta y Gestión de Inventarios InvenStock, es el responsable del tratamiento legítimo, controlado e informado de sus datos personales.

2. DATOS PERSONALES SUJETOS A TRATAMIENTO
Para cumplir con las finalidades descritas en este aviso, se recaban los siguientes datos:
a) Datos de identificación fiscal: Nombre, Razón Social, RFC y Código Postal del domicilio fiscal (conforme a los requisitos de facturación CFDI 4.0 del SAT).
b) Datos de contacto: Número telefónico y/o correo electrónico para envío de comprobantes y notificaciones de pedidos.
c) Datos transaccionales: Historial de compras, productos adquiridos, montos pagados, método de pago (efectivo, tarjeta o crédito) y registros de devoluciones.

3. FINALIDADES DEL TRATAMIENTO
• Finalidades Primarias (necesarias para el servicio):
  - Procesamiento de ventas, cobranza y emisión de tickets o facturas electrónicas.
  - Control de inventario, garantías de compra y gestión de saldos pendientes en cuenta de crédito.
  - Cumplimiento de obligaciones fiscales, contables y mercantiles ante el Servicio de Administración Tributaria (SAT).
• Finalidades Secundarias:
  - Generación de reportes estadísticos internos y análisis de rotación de productos.
  - En ningún caso los datos personales se transfieren a terceros para fines de publicidad no solicitada ni venta de perfiles de consumo.

4. EJERCICIO DE DERECHOS ARCO (Acceso, Rectificación, Cancelación y Oposición)
El titular o su representante legal debidamente acreditado podrá ejercer sus derechos ARCO directamente mediante las herramientas provistas en la aplicación:
• Acceso: Descarga y consulta de su información en cualquier momento mediante la exportación a formato abierto CSV.
• Rectificación: Modificación inmediata de nombres, RFC, teléfono o datos de contacto en el módulo de Clientes y Proveedores.
• Cancelación: Eliminación de sus datos personales mediante la función de Borrado de Módulo o solicitando la supresión de su ficha.
• Oposición: Solicitud de no tratamiento para fines secundarios comunicándolo al responsable en el establecimiento.

5. SEGURIDAD Y TRANSFERENCIA DE DATOS
Sus datos personales se conservan bajo medidas de seguridad administrativas, técnicas y físicas que garantizan su confidencialidad. Los datos se almacenan localmente en el dispositivo y, en caso de inicio de sesión con Google, se transmiten de forma cifrada mediante protocolos TLS/SSL a la base de datos segura en la nube (Google Cloud / Firebase). No se realizan transferencias comerciales a terceros.

6. CAMBIOS AL AVISO DE PRIVACIDAD
Cualquier modificación a este aviso se pondrá a disposición de los titulares a través de esta sección en los ajustes de la aplicación.
'''
          : '''
PRIVACY NOTICE & CONSUMER PRIVACY RIGHTS
Compliant with the California Consumer Privacy Act (CCPA), California Privacy Rights Act (CPRA), and guidelines enforced by the Federal Trade Commission (FTC).

1. RESPONSIBLE ENTITY
"$bizName" (Tax ID / EIN: $taxId), operating the InvenStock Retail POS & Inventory Management System, respects your privacy and is committed to protecting your personal information.

2. CATEGORIES OF PERSONAL INFORMATION COLLECTED
• Identifiers: Customer Name, Business EIN/SSN, Email Address, Telephone Number, and Billing/Shipping ZIP Code.
• Commercial Information: Records of products purchased, invoice amounts, returns, credit terms, and payment methods.
• Financial & Tax Records: Sales tax reporting information required under IRS rules and State Departments of Revenue.

3. PURPOSE OF COLLECTION & PROCESSING
• Fulfilling commercial retail sales, issuing thermal receipts and formal sales invoices.
• Managing customer store credits, returns, and inventory stock availability.
• Complying with federal and state sales tax reporting, record retention, and audit obligations.

4. "DO NOT SELL OR SHARE MY PERSONAL INFORMATION"
We strictly enforce a ZERO-DATA-SALE policy:
• We DO NOT sell, rent, monetize, or disclose your personal information or transaction history to data brokers, advertising networks, or third-party marketing services.
• Data is processed strictly for the operational needs of this business.

5. CONSUMER RIGHTS (RIGHT TO KNOW, CORRECT & DELETE)
Consumers may exercise their statutory privacy rights directly through the software:
• Right to Know & Data Portability: You may request and download a full export of your personal data record in open CSV format.
• Right to Correct: Update inaccurate contact information, tax IDs, or addresses at any time in the Clients module.
• Right to Delete: Request complete erasure of your customer profile or transaction records via the Database Maintenance tools.
• Right to Non-Discrimination: Exercising your privacy rights will never result in degraded service quality or altered pricing.
''';

  static String _terms(bool isMexico, String bizName) {
    final jurisdiction = isMexico
        ? 'las leyes de los Estados Unidos Mexicanos y la normativa del SAT'
        : 'the laws of the United States, applicable State laws, and IRS rules';
    return '''
TÉRMINOS Y CONDICIONES GENERALES DE USO
Sistema InvenStock - Punto de Venta (POS) y Control de Inventarios

1. ACEPTACIÓN DE LOS TÉRMINOS
Al acceder, registrarse o utilizar esta aplicación móvil de Punto de Venta, el usuario (comerciante, administrador o cajero) manifiesta haber leído, comprendido y aceptado en su totalidad los presentes Términos y Condiciones, así como el Aviso de Privacidad y la Política de Cookies.

2. LICENCIA DE USO Y NATURALEZA DEL SOFTWARE
Se concede al usuario una licencia personal, no exclusiva, intransferible y revocable para utilizar el software InvenStock con fines de gestión comercial, administración de inventarios, registro de ventas, cálculo de tributos y emisión de comprobantes mercantiles para el negocio "$bizName".

3. OBLIGACIONES Y RESPONSABILIDADES DEL USUARIO
• Veracidad de la Información: El usuario es el único responsable de la autenticidad y precisión de los datos ingresados en el sistema (precios, códigos de barras, RFC, Tax ID, tasas de impuestos y datos de clientes).
• Cumplimiento Fiscal: El usuario reconoce que el software es una herramienta auxiliar de registro. La determinación final, declaración y entero de obligaciones tributarias (como el IVA en México o el Sales Tax en EE. UU.) es responsabilidad exclusiva del contribuyente titular del negocio ante $jurisdiction.
• Custodia de Credenciales: El usuario es responsable de mantener la confidencialidad de su cuenta de acceso (Google o cuenta local en el dispositivo).

4. PROPIEDAD INTELECTUAL Y DERECHOS DE AUTOR
El diseño visual, código fuente, logotipos y funcionalidades de la aplicación están protegidos por las leyes de propiedad intelectual internacionales. Queda prohibida la ingeniería inversa, descompilación no autorizada o distribución ilícita del software.

5. CONTINUIDAD DEL SERVICIO Y RESPALDO
• Modo Local: Los datos se conservan en la memoria persistente del dispositivo móvil del usuario. Se recomienda realizar exportaciones periódicas en formato CSV.
• Modo Nube: Al autenticarse con una cuenta de Google, los datos se sincronizan con los servidores en la nube de Google Firebase.
• La plataforma no se responsabiliza por pérdidas de información derivadas de extravío físico del dispositivo, daños de hardware no respaldados o configuraciones de fábrica ejecutadas por el usuario.

6. HERRAMIENTAS DE BORRADO Y PORTABILIDAD
La aplicación provee opciones autónomas para exportar datos a CSV y borrar de forma modular e irreversible productos, clientes, ventas o restablecer la configuración. El usuario asume plena responsabilidad al confirmar dichas acciones de mantenimiento.

7. JURISDICCIÓN Y LEGISLACIÓN APLICABLE
Para la interpretación y cumplimiento de estos Términos, las partes se someten a la legislación comercial correspondiente a la jurisdicción donde se encuentra domiciliado el comercio titular ($bizName).
''';
  }

  static String _cookiesPolicy() => '''
POLÍTICA DE USO DE COOKIES Y ALMACENAMIENTO LOCAL

1. ¿QUÉ SON LAS COOKIES Y EL ALMACENAMIENTO EN APLICACIONES MÓVILES?
A diferencia de los sitios web tradicionales que emplean cookies HTTP estándar de navegador, las aplicaciones móviles utilizan tecnologías análogas de almacenamiento local seguro como SharedPreferences, almacenamiento interno en memoria caché y bases de datos locales (JSON y Firestore Offline Persistence). En este documento, el término "Cookies" abarca dichas tecnologías de almacenamiento y gestión de sesión.

2. TECNOLOGÍAS UTILIZADAS EN ESTA APLICACIÓN
Esta aplicación utiliza exclusivamente tecnologías de almacenamiento con fines técnicos y operativos indispensables:

a) Tokens de Sesión y Autenticación (Estrictamente Necesarios):
   • Token de autenticación de Google Sign-In.
   • Token seguro de sesión de Firebase Authentication para validar la identidad del usuario y autorizar la lectura/escritura en la base de datos de su propio comercio.

b) Almacenamiento Local de Preferencias (Funcionales):
   • Preferencia de inicio de sesión activo (cuenta Google o cuenta local).
   • Configuración personalizada: régimen fiscal (México o EE. UU.), símbolo de moneda, tasa de impuesto y logotipo optimizado en base64 para acelerar la impresión del ticket.

c) Caché de Inventario Offline (Rendimiento):
   • Almacenamiento en caché de productos y clientes para permitir el funcionamiento continuo del Punto de Venta aun en situaciones donde se pierda la conectividad a Internet.

3. AUSENCIA TOTAL DE COOKIES DE TERCEROS Y RASTREO PUBLICITARIO
Declaramos enfáticamente que:
• NO utilizamos cookies de seguimiento entre aplicaciones (Cross-App Tracking).
• NO compartimos identificadores publicitarios (Advertising ID / GAID) con empresas de publicidad.
• NO existen redes de publicidad ni herramientas invasivas de analítica que moneticen sus hábitos de consumo.

4. CÓMO GESTIONAR O BORRAR EL ALMACENAMIENTO LOCAL
El usuario tiene el control total de sus datos almacenados:
• Desde la aplicación: En la pestaña "Ajustes", puede restablecer la configuración, vaciar módulos o cerrar sesión para invalidar los tokens.
• Desde el sistema: En los Ajustes del dispositivo > Aplicaciones > InvenStock > Almacenamiento, puede "Borrar caché" o "Borrar datos" en cualquier momento.
''';

  static String _dataCollection(String bizName) => '''
POLÍTICA DE RECOPILACIÓN Y TRATAMIENTO DE DATOS

En cumplimiento de los principios de licitud, consentimiento, información, calidad, finalidad, lealtad, proporcionalidad y responsabilidad reconocidos internacionalmente:

1. PRINCIPIO DE MINIMIZACIÓN DE DATOS
La aplicación InvenStock recopila exclusivamente los datos indispensables para operar un sistema de Punto de Venta (POS) eficiente, legal y confiable para "$bizName".

2. MAPA DE RECOPILACIÓN DE DATOS POR MÓDULO

A. DATOS DEL COMERCIO Y FISCALES:
• Nombre comercial y razón social.
• Identificador fiscal (RFC en México / EIN o SSN en EE. UU.) y Código Postal / ZIP Code (necesarios para comprobantes fiscales y cálculo de IVA/Sales Tax).
• Domicilio y teléfono del establecimiento comercial.
• Logotipo del comercio (almacenado como imagen comprimida para impresión en tickets).

B. CATÁLOGO DE PRODUCTOS E INVENTARIO:
• Nombre del producto, descripción, código de barras (EAN-13, UPC o personalizado).
• Costo de adquisición, precio de venta al público y unidad de medida.
• Cantidad en existencia (stock actual y stock mínimo para alertas).

C. CARTERA DE CLIENTES Y PROVEEDORES:
• Nombre del cliente o contacto comercial del proveedor.
• RFC o Tax ID del receptor de factura.
• Número telefónico y dirección para envíos y cobranza.
• Límite de crédito y saldo pendiente de pago.

D. HISTORIAL TRANSACCIONAL Y CAJA:
• Folio consecutivo de ticket o factura.
• Fecha, hora y desglose de artículos vendidos.
• Desglose de impuestos (IVA general o tasa cero en México; Sales Tax estatal en EE. UU.).
• Medio de pago utilizado (Efectivo, Tarjeta de Crédito/Débito, Transferencia bancaria).
• Registro de devoluciones y reingresos a almacén.
• Egresos operativos y gastos del negocio.

3. DERECHOS DE PROPIEDAD DEL USUARIO SOBRE SUS DATOS
• Sus datos le pertenecen a usted: El comercio es el único propietario legítimo de su base de datos de productos, clientes y ventas.
• Portabilidad Completa: Puede generar en cualquier momento archivos en formato estándar CSV (compatibles con Excel, Google Sheets y sistemas ERP) de sus productos, clientes y ventas.
• Derecho al Olvido y Borrado Selectivo: Puede eliminar de forma independiente productos, clientes, ventas o la configuración completa desde el módulo de Ajustes.
• Resguardo Fiscal: Conforme al Artículo 30 del Código Fiscal de la Federación (México) y regulaciones del IRS (EE. UU.), el comerciante debe conservar sus comprobantes de venta durante el periodo legal establecido.
''';
}
