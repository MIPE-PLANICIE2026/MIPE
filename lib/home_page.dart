import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'login_controller.dart';
import 'password_dialog.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'offline_sync_service.dart';
import 'catalogos_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Color brandBlue = const Color(0xFF008DC5);
  final Color brandGreen = const Color(0xFF1DB954);
  final Color darkBlue = const Color(0xFF005F86);

  final LoginController loginController = Get.find<LoginController>();
  Timer? _visitorCodeTimer;
  String _visitorCode = '······';
  String _visitorCodeStatus = 'Cargando código';
  int _visitorCodeSeconds = 0;
  bool _loadingVisitorCode = false;
  bool _hasVisitorCode = false;

  @override
  void initState() {
    super.initState();
    if (_esAdministradorPrincipal()) {
      _actualizarCodigoVisitante();
      _visitorCodeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_hasVisitorCode || _loadingVisitorCode) return;
        if (_visitorCodeSeconds <= 1) {
          _actualizarCodigoVisitante();
        } else {
          setState(() {
            _visitorCodeSeconds--;
            _visitorCodeStatus = 'Cambia en $_visitorCodeSeconds s';
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _visitorCodeTimer?.cancel();
    super.dispose();
  }

  Future<void> _actualizarCodigoVisitante({
    String? password,
    bool forzarNuevo = false,
  }) async {
    if (_loadingVisitorCode || !mounted) return;
    setState(() => _loadingVisitorCode = true);
    try {
      final result = await loginController.obtenerCodigoVisitante(
        confirmarPassword: password,
        forzarNuevo: forzarNuevo,
      );
      if (!mounted) return;
      final seconds =
          (int.tryParse('${result['cambia_en_segundos']}') ?? 60).clamp(1, 60);
      setState(() {
        _hasVisitorCode = true;
        _visitorCode = result['codigo'].toString();
        _visitorCodeSeconds = seconds;
        _visitorCodeStatus = 'Cambia en $_visitorCodeSeconds s';
      });
    } catch (e) {
      if (!mounted) return;
      final error = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _hasVisitorCode = false;
        _visitorCode = '······';
        _visitorCodeSeconds = 0;
        _visitorCodeStatus =
            error.contains('Confirma tu contraseña')
                ? 'Toca para confirmar tu contraseña'
                : error;
      });
    } finally {
      if (mounted) setState(() => _loadingVisitorCode = false);
    }
  }

  Future<void> _confirmarClaveParaCodigo() async {
    final clave = await pedirPasswordDialog(
      titulo: 'Confirmar administrador',
    );
    if (clave != null && clave.isNotEmpty) {
      await _actualizarCodigoVisitante(password: clave, forzarNuevo: true);
    }
  }

  Widget _buildVisitorCodeCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF168B59).withOpacity(0.18)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF168B59).withOpacity(0.08),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF168B59).withOpacity(0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(Icons.key_rounded, color: Color(0xFF168B59)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CÓDIGO DE VISITANTE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.blueGrey.shade600,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _visitorCode,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF17324D),
                    letterSpacing: 4,
                  ),
                ),
                Text(
                  _visitorCodeStatus,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF168B59),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Actualizar código',
            onPressed:
                _loadingVisitorCode
                    ? null
                    : () {
                      final password = loginController.passwordEnMemoria;
                      if (password == null || password.isEmpty) {
                        _confirmarClaveParaCodigo();
                      } else {
                        _actualizarCodigoVisitante(forzarNuevo: true);
                      }
                    },
            icon:
                _loadingVisitorCode
                    ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(
                      Icons.refresh_rounded,
                      color: Color(0xFF168B59),
                    ),
          ),
        ],
      ),
    );
  }

  Set<String> _obtenerModulos() {
    String lectura = loginController.loggedInUser.value?['lectura'] ?? '';

    if (lectura.trim().isEmpty) {
      return {};
    }

    return lectura.split(',').map((e) => e.trim().toLowerCase()).toSet();
  }

  bool _esAdministradorPrincipal() {
    return loginController.loggedInUser.value?['admin']?.toString().trim() ==
        'S';
  }

  void _editarCuentaAdministrador() {
    Get.dialog(const _MiCuentaDialog());
  }

  @override
  Widget build(BuildContext context) {
    final lectura = _obtenerModulos();
    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      body: Stack(
        children: [
          RefreshIndicator(
            color: brandBlue,
            onRefresh: () async {
              setState(() {});
              await Future.delayed(const Duration(milliseconds: 700));
            },
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 150.0,
                  pinned: true,
                  backgroundColor: darkBlue,
                  elevation: 0,
                  title: const Text(
                    "LA PLANICIE",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 3,
                      color: Colors.white70,
                    ),
                  ),
                  flexibleSpace: FlexibleSpaceBar(
                    background: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [brandBlue, darkBlue]),
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(50),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: darkBlue.withOpacity(0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: -40,
                            left: -40,
                            child: CircleAvatar(
                              radius: 80,
                              backgroundColor: Colors.white.withOpacity(0.05),
                            ),
                          ),
                          Positioned(
                            bottom: 20,
                            right: -30,
                            child: CircleAvatar(
                              radius: 60,
                              backgroundColor: Colors.white.withOpacity(0.05),
                            ),
                          ),
                          _buildUserInfoContent(),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    Container(
                      margin: const EdgeInsets.only(right: 15),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                        ),
                      ),
                      child: IconButton(
                        icon: const Icon(
                          Icons.info_outline,
                          color: Colors.white,
                        ),
                        onPressed: () => _showDevDialog(context),
                      ),
                    ),
                  ],
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
                    child: Column(
                      children: [
                        if (_esAdministradorPrincipal())
                          _buildVisitorCodeCard(),
                        const SizedBox(height: 20),
                        if (lectura.contains("mapa"))
                          _buildActionCard(
                            title: "MAPA DE BLOQUES",
                            subtitle: "Control De Aspersion",
                            icon: Icons.map_rounded,
                            gradient: [brandGreen, const Color(0xFF158A3E)],
                            onTap: () => Get.toNamed('/consultaexcel'),
                          ),
                        const SizedBox(height: 20),
                        if (lectura.contains("almacen"))
                          _buildActionCard(
                            title: "ALMACEN",
                            subtitle: "Control De Entrada De Plaguicidas",
                            icon: Icons.storage_rounded,
                            gradient: [
                              const Color(0xFF38158A),
                              const Color(0xFF38158A),
                            ],
                            onTap: () => Get.toNamed('/historialaseguramiento'),
                          ),
                        if (_esAdministradorPrincipal() ||
                            lectura.contains('ica')) ...[
                          const SizedBox(height: 20),
                          _buildActionCard(
                            title: "REGISTROS ICA",
                            subtitle: "Monitoreo de Thrips en Poscosecha",
                            icon: Icons.assignment_turned_in_rounded,
                            gradient: [
                              const Color(0xFF00897B),
                              const Color(0xFF005B4F),
                            ],
                            onTap: () => Get.toNamed('/ica'),
                          ),
                        ],
                        if ((_esAdministradorPrincipal() ||
                                lectura.contains('mi_firma')) &&
                            !loginController.esVisitante) ...[
                          const SizedBox(height: 14),
                          _buildActionCard(
                            title: 'MI FIRMA',
                            subtitle: 'Registrar o actualizar mi firma',
                            icon: Icons.draw_rounded,
                            gradient: [
                              const Color.fromARGB(255, 72, 61, 216),
                              const Color.fromARGB(255, 97, 90, 192),
                            ],
                            onTap: () => Get.toNamed('/mi-firma'),
                          ),
                        ],
                        if (_esAdministradorPrincipal()) ...[
                          const SizedBox(height: 20),
                          _buildActionCard(
                            title: "GESTIÓN DE LISTAS",
                            subtitle: "Listas desplegables",
                            icon: Icons.list_alt_rounded,
                            gradient: [
                              const Color(0xFF008DC5),
                              const Color(0xFF005F86),
                            ],
                            onTap: () => Get.to(() => const CatalogosPage()),
                          ),
                        ],
                        if (_esAdministradorPrincipal() ||
                            lectura.contains('administracion')) ...[
                          const SizedBox(height: 20),
                          _buildActionCard(
                            title: "ADMINISTRACIÓN",
                            subtitle: "Panel de control de personal",
                            icon: Icons.admin_panel_settings_rounded,
                            gradient: [
                              const Color(0xFF455A64),
                              const Color(0xFF263238),
                            ],
                            onTap: () => Get.toNamed('/gestusu'),
                          ),
                        ],
                        if (_esAdministradorPrincipal() ||
                            lectura.contains('respaldo')) ...[
                          const SizedBox(height: 20),
                          _buildActionCard(
                            title: "RESPALDO Y LIMPIEZA",
                            subtitle: "Borrar y respaldar datos",
                            icon: Icons.backup_rounded,
                            gradient: [
                              const Color(0xFF8B1E2D),
                              const Color(0xFF5B111C),
                            ],
                            onTap: () => Get.toNamed('/respaldo-limpieza'),
                          ),
                        ],
                        const SizedBox(height: 50),
                        _buildLogoutButton(),
                        const SizedBox(height: 50),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_esAdministradorPrincipal())
            Positioned(
              left: 16,
              bottom: 18,
              child: Tooltip(
                message: 'Mi cuenta del administrador',
                child: Material(
                  color: Colors.white,
                  elevation: 12,
                  shadowColor: const Color(0xFF183B56).withOpacity(0.25),
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    onTap: _editarCuentaAdministrador,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFF168B59).withOpacity(0.28),
                        ),
                      ),
                      child: const Icon(
                        Icons.manage_accounts_rounded,
                        color: Color(0xFF168B59),
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: _esAdministradorPrincipal() ? 86 : 16,
            right: 16,
            bottom: 18,
            child: const _OfflineSyncPanel(),
          ),
        ],
      ),
    );
  }

  Widget _buildUserInfoContent() {
    String nombre =
        loginController.loggedInUser.value?['nombres'] ?? "Operario";

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Spacer(),
            const Text(
              "Panel de Control MIPE",
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            Text(
              "HOLA, ${nombre.split(' ')[0].toUpperCase()}",
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            Container(
              margin: const EdgeInsets.only(top: 10),
              height: 2,
              width: 40,
              color: Colors.white30,
            ),
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: brandGreen,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                "SESIÓN ACTIVA",
                style: TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> gradient,
    required VoidCallback onTap,
  }) {
    return Container(
      height: 130,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: gradient),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: gradient[1].withOpacity(0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashColor: Colors.white24,
          highlightColor: Colors.white10,
          borderRadius: BorderRadius.circular(30),
          child: Padding(
            padding: const EdgeInsets.all(25),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(icon, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, color: Colors.white54),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutButton() {
    return InkWell(
      onTap: () {
        Get.dialog(
          Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),

            child: Container(
              padding: const EdgeInsets.all(22),

              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),

              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 🔥 ICONO
                  Container(
                    padding: const EdgeInsets.all(16),

                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.10),
                      shape: BoxShape.circle,
                    ),

                    child: const Icon(
                      Icons.logout_rounded,
                      color: Colors.redAccent,
                      size: 42,
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 🔥 TITULO
                  const Text(
                    "Cerrar sesión",
                    style: TextStyle(
                      color: Color(0xFF1E293B),
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // 🔥 MENSAJE
                  Text(
                    "¿Seguro que deseas salir del sistema?",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 25),

                  // 🔥 BOTONES
                  Row(
                    children: [
                      // CANCELAR
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.grey[700],
                            side: BorderSide(color: Colors.grey.shade300),

                            padding: const EdgeInsets.symmetric(vertical: 14),

                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),

                          onPressed: () => Get.back(),

                          child: const Text(
                            "Cancelar",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      // SALIR
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                            elevation: 0,

                            padding: const EdgeInsets.symmetric(vertical: 14),

                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),

                          onPressed: () {
                            Get.back();
                            loginController.logout();
                          },

                          child: const Text(
                            "Salir",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },

      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12),

        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFF5252), Color(0xFFD32F2F)],
          ),

          borderRadius: BorderRadius.circular(20),

          boxShadow: [
            BoxShadow(color: Colors.red.withOpacity(0.25), blurRadius: 10),
          ],
        ),

        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.logout_rounded, color: Colors.white),

            SizedBox(width: 10),

            Text(
              "SALIR",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDevDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (_) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(25),
            ),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(
                  colors: [Color(0xFF008DC5), Color(0xFF005F86)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),

              child: Stack(
                children: [
                  // 🌸 CLAVEL SUPERIOR
                  Positioned(
                    top: -15,
                    right: -10,
                    child: Opacity(
                      opacity: 0.14,
                      child: Transform.rotate(
                        angle: 0.3,
                        child: const Icon(
                          Icons.local_florist_rounded,
                          size: 95,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),

                  // 🌸 CLAVEL INFERIOR
                  Positioned(
                    bottom: -18,
                    left: -10,
                    child: Opacity(
                      opacity: 0.10,
                      child: Transform.rotate(
                        angle: -0.4,
                        child: const Icon(
                          Icons.local_florist_rounded,
                          size: 85,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),

                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ICONO
                      Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.code_rounded,
                          color: Colors.white,
                          size: 45,
                        ),
                      ),

                      const SizedBox(height: 18),

                      // TITULO
                      const Text(
                        "DESARROLLADOR",
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          letterSpacing: 2,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      // NOMBRE
                      const Text(
                        "ANGEL FERNANDEZ",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),

                      const SizedBox(height: 6),

                      // CARGO
                      const Text(
                        "PASANTE DE SISTEMAS",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 20),

                      // TELEFONO
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          await Clipboard.setData(
                            const ClipboardData(text: '3028329414'),
                          );

                          Get.snackbar(
                            "Copiado",
                            "Número copiado al portapapeles",
                            backgroundColor: Colors.green,
                            colorText: Colors.white,
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            children: const [
                              Icon(
                                FontAwesomeIcons.whatsapp,
                                color: Colors.white,
                              ),

                              SizedBox(width: 12),

                              Expanded(
                                child: Text(
                                  "WhatsApp: 302 8329414",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),

                              Icon(Icons.copy, color: Colors.white70, size: 18),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // CORREO
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          await Clipboard.setData(
                            const ClipboardData(
                              text: 'angel.manuel.fernandez2005@gmail.com',
                            ),
                          );

                          Get.snackbar(
                            "Copiado",
                            "Correo copiado al portapapeles",
                            backgroundColor: Colors.green,
                            colorText: Colors.white,
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            children: const [
                              Icon(
                                FontAwesomeIcons.envelope,
                                color: Colors.white,
                              ),

                              SizedBox(width: 12),

                              Expanded(
                                child: Text(
                                  "angel.manuel.fernandez2005@gmail.com",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),

                              Icon(Icons.copy, color: Colors.white70, size: 18),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // BOTON
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF008DC5),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => Get.back(),
                          child: const Text(
                            "CERRAR",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

class _OfflineSyncPanel extends StatefulWidget {
  const _OfflineSyncPanel();

  @override
  State<_OfflineSyncPanel> createState() => _OfflineSyncPanelState();
}

class _OfflineSyncPanelState extends State<_OfflineSyncPanel> {
  int _pending = 0;
  bool _syncing = false;
  bool _minimized = true;
  Timer? _timer;

  LoginController get _loginController => Get.find<LoginController>();

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final count = await OfflineSyncService.pendingCount();
    final subiendo = OfflineSyncService.sincronizando;
    if (mounted && (count != _pending || subiendo != _syncing)) {
      setState(() {
        _pending = count;
        _syncing = subiendo;
      });
    }
  }

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    // Si ya hay una subida en curso, se espera esa misma (no se duplica).
    final synced = await OfflineSyncService.syncPending(
      supabaseUrl: _loginController.supabaseUrl,
      apiKey: _loginController.apiKey,
    );
    final quedan = await OfflineSyncService.pendingCount();
    final error = OfflineSyncService.ultimoErrorServidor;
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _pending = quedan;
    });

    final String titulo;
    final String detalle;
    final Color color;
    if (quedan == 0) {
      titulo = 'Sincronización completa';
      detalle =
          synced > 0
              ? '$synced registro${synced == 1 ? '' : 's'} subido${synced == 1 ? '' : 's'} a la nube.'
              : 'No hay datos pendientes.';
      color = const Color(0xFF16794A);
    } else if (error != null) {
      final faltanColumnas =
          error.contains('PGRST204') ||
          error.contains('42703') ||
          error.toLowerCase().contains('could not find the');
      titulo = 'El servidor rechazó $quedan registro${quedan == 1 ? '' : 's'}';
      detalle =
          faltanColumnas
              ? 'A Supabase le faltan columnas: ejecuta los SQL de firmas en el SQL Editor y vuelve a sincronizar.'
              : 'Siguen guardados en el celular. Detalle: $error';
      color = Colors.red.shade700;
    } else {
      titulo = synced > 0 ? 'Subida parcial' : 'Sin conexión';
      detalle =
          '${synced > 0 ? 'Se subieron $synced. ' : ''}Quedan $quedan pendiente${quedan == 1 ? '' : 's'} en el celular; se reintentará automáticamente.';
      color = const Color(0xFF8A5A00);
    }
    Get.snackbar(
      titulo,
      detalle,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: color,
      colorText: Colors.white,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
      borderRadius: 16,
      duration: const Duration(seconds: 5),
    );
  }

  void _showDetails() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder:
          (sheetContext) => _SyncDetailsSheet(
            pending: _pending,
            syncing: _syncing,
            onSync: () async {
              // Cierra la hoja y muestra el progreso en la nube.
              Navigator.of(sheetContext).pop();
              await _syncNow();
            },
          ),
    );
  }

  void _minimizeFromSwipe(DragEndDetails details) {
    if ((details.primaryVelocity ?? 0) > 350) {
      setState(() => _minimized = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPending = _pending > 0;
    final accent =
        hasPending ? const Color(0xFFE18A19) : const Color(0xFF168B59);
    final icon =
        hasPending ? Icons.cloud_upload_rounded : Icons.cloud_done_rounded;

    return GestureDetector(
      onHorizontalDragEnd: _minimizeFromSwipe,
      child:
          _minimized
              ? Align(
                alignment: Alignment.centerRight,
                child: _buildMinimized(accent, icon),
              )
              : _buildExpanded(accent, icon, hasPending),
    );
  }

  Widget _buildExpanded(Color accent, IconData icon, bool hasPending) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withOpacity(0.22)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF183B56).withOpacity(0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: _showDetails,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(icon, color: accent, size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasPending
                            ? 'Datos pendientes por cargar'
                            : 'Datos protegidos',
                        style: const TextStyle(
                          color: Color(0xFF17324D),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        hasPending
                            ? '$_pending registro${_pending == 1 ? '' : 's'} esperan conexión'
                            : 'Todo está sincronizado y disponible offline',
                        style: TextStyle(
                          color: Colors.blueGrey.shade600,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasPending)
                  IconButton(
                    tooltip: 'Sincronizar ahora',
                    onPressed: _syncing ? null : _syncNow,
                    icon:
                        _syncing
                            ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: accent,
                              ),
                            )
                            : Icon(Icons.sync_rounded, color: accent),
                  )
                else
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.blueGrey.shade300,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMinimized(Color accent, IconData icon) {
    return Material(
      color: Colors.white,
      elevation: 12,
      shadowColor: const Color(0xFF183B56).withOpacity(0.25),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _showDetails,
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withOpacity(0.28)),
          ),
          child:
              _syncing
                  ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: accent,
                    ),
                  )
                  : Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Icon(icon, color: accent, size: 28),
                      if (_pending > 0)
                        Positioned(
                          top: 6,
                          right: 5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$_pending',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
        ),
      ),
    );
  }
}

class _SyncDetailsSheet extends StatelessWidget {
  final int pending;
  final bool syncing;
  final Future<void> Function() onSync;

  const _SyncDetailsSheet({
    required this.pending,
    required this.syncing,
    required this.onSync,
  });

  @override
  Widget build(BuildContext context) {
    final hasPending = pending > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Icon(
                  hasPending
                      ? Icons.cloud_upload_rounded
                      : Icons.cloud_done_rounded,
                  color:
                      hasPending
                          ? const Color(0xFFE18A19)
                          : const Color(0xFF168B59),
                  size: 30,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Estado de sincronización',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF17324D),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              hasPending
                  ? 'Hay $pending registro${pending == 1 ? '' : 's'} guardado${pending == 1 ? '' : 's'} en este dispositivo. Se cargarán en Supabase cuando exista conexión.'
                  : 'No hay datos pendientes. La aplicación conserva la información disponible para trabajar sin internet.',
              style: TextStyle(color: Colors.blueGrey.shade700, height: 1.45),
            ),
            const SizedBox(height: 20),
            if (hasPending)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: syncing ? null : onSync,
                  icon:
                      syncing
                          ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                          : const Icon(Icons.sync_rounded),
                  label: Text(
                    syncing ? 'Sincronizando...' : 'Sincronizar ahora',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF008DC5),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}


/// Diálogo "Mi cuenta" (cambiar contraseña del administrador).
/// Los controladores se liberan en dispose(), cuando el diálogo ya terminó
/// de cerrarse, para evitar la pantalla roja al cancelar.
class _MiCuentaDialog extends StatefulWidget {
  const _MiCuentaDialog();

  @override
  State<_MiCuentaDialog> createState() => _MiCuentaDialogState();
}

class _MiCuentaDialogState extends State<_MiCuentaDialog> {
  final LoginController _loginController = Get.find<LoginController>();
  late final TextEditingController _identificacionCtrl = TextEditingController(
    text:
        _loginController.loggedInUser.value?['identificacion']?.toString() ??
        '',
  );
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _ocultarPassword = true;

  @override
  void dispose() {
    _identificacionCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
              // Evita el crash de Flutter (_dependents.isEmpty) cuando el
              // diálogo se cierra con el botón atrás o tocando fuera de él,
              // sin pasar por los botones Cancelar/X/Guardar: quitamos el
              // foco del campo antes de permitir el cierre real.
              canPop: false,
              onPopInvokedWithResult: (didPop, result) {
                if (didPop) return;
                Get.closeAllSnackbars();
                FocusManager.instance.primaryFocus?.unfocus();
                Get.back();
              },
              child: Dialog(
                backgroundColor: Colors.transparent,
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 28,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF15334A).withOpacity(0.22),
                          blurRadius: 28,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(22, 22, 18, 22),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF159A68), Color(0xFF08734E)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(17),
                                ),
                                child: const Icon(
                                  Icons.manage_accounts_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Mi cuenta',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    SizedBox(height: 3),
                                    Text(
                                      'Administrador',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  Get.closeAllSnackbars();
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  Get.back();
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Actualiza tu contraseña de acceso.',
                                style: TextStyle(
                                  color: Colors.blueGrey.shade700,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 18),
                              TextField(
                                controller: _identificacionCtrl,
                                enabled: false,
                                decoration: InputDecoration(
                                  labelText: 'Usuario',
                                  prefixIcon: const Icon(
                                    Icons.person_outline_rounded,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFFEDEFF0),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(15),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 13),
                              TextField(
                                controller: _passwordCtrl,
                                obscureText: _ocultarPassword,
                                decoration: InputDecoration(
                                  labelText: 'Nueva contraseña',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: IconButton(
                                    onPressed:
                                        () => setState(
                                          () =>
                                              _ocultarPassword =
                                                  !_ocultarPassword,
                                        ),
                                    icon: Icon(
                                      _ocultarPassword
                                          ? Icons.visibility_off_rounded
                                          : Icons.visibility_rounded,
                                    ),
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFFF4F7F8),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(15),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () {
                                        Get.closeAllSnackbars();
                                        FocusManager.instance.primaryFocus
                                            ?.unfocus();
                                        Get.back();
                                      },
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                      ),
                                      child: const Text('Cancelar'),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: () async {
                                        final nuevaPassword = _passwordCtrl.text;
                                        if (nuevaPassword.isEmpty) {
                                          Get.snackbar(
                                            'Datos incompletos',
                                            'Escribe la nueva contraseña.',
                                          );
                                          return;
                                        }
                                        final ok = await _loginController
                                            .actualizarCuentaAdministrador(
                                              nuevaPassword: nuevaPassword,
                                            );
                                        if (ok) {
                                          Get.closeAllSnackbars();
                                          FocusManager.instance.primaryFocus
                                              ?.unfocus();
                                          Get.back();
                                          Get.snackbar(
                                            'Cuenta actualizada',
                                            'Tu contraseña fue cambiada.',
                                          );
                                        } else {
                                          Get.closeAllSnackbars();
                                          Get.snackbar(
                                            'No se pudo guardar',
                                            _loginController
                                                    .message
                                                    .value
                                                    .isNotEmpty
                                                ? _loginController.message.value
                                                : 'Revisa que el usuario no esté en uso e intenta de nuevo.',
                                          );
                                        }
                                      },
                                      icon: const Icon(Icons.check_rounded),
                                      label: const Text('Guardar'),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xFF12885C,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
  }
}
