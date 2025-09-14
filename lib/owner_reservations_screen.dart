import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'login_screen.dart';
import 'config.dart';

class OwnerReservationsScreen extends StatefulWidget {
  const OwnerReservationsScreen({super.key});

  @override
  State<OwnerReservationsScreen> createState() => _OwnerReservationsScreenState();
}

class _OwnerReservationsScreenState extends State<OwnerReservationsScreen> {
  List<dynamic> _reservations = [];
  bool _isLoading = true;
  String _errorMessage = '';
  String _filterStatus = 'all';

  final String baseUrl = Config.baseUrl;

  @override
  void initState() {
    super.initState();
    _loadReservations();
  }

  Future<void> _loadReservations() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');

    if (token == null) {
      _redirectToLogin();
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/reservations/'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final reservations = json.decode(response.body) as List;
        setState(() {
          _reservations = reservations;
          _isLoading = false;
        });
      } else if (response.statusCode == 401) {
        _redirectToLogin();
      } else {
        setState(() {
          _errorMessage = 'Erro ao carregar reservas';
          _isLoading = false;
        });
      }
    } catch (error) {
      setState(() {
        _errorMessage = 'Erro de conexão';
        _isLoading = false;
      });
    }
  }

  void _redirectToLogin() {
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  List<dynamic> get _filteredReservations {
    if (_filterStatus == 'all') return _reservations;
    return _reservations.where((r) => r['status'] == _filterStatus).toList();
  }

  Map<String, dynamic> _getStatusInfo(String status) {
    switch (status) {
      case 'pendente':
        return {
          'text': 'Pendente',
          'color': Colors.orange,
          'icon': Icons.schedule,
        };
      case 'confirmed':
        return {
          'text': 'Confirmada',
          'color': Colors.green,
          'icon': Icons.check_circle,
        };
      case 'cancelled':
        return {
          'text': 'Cancelada',
          'color': Colors.red,
          'icon': Icons.cancel,
        };
      default:
        return {
          'text': status,
          'color': Colors.grey,
          'icon': Icons.info,
        };
    }
  }

  int _getReservationCount(String status) {
    if (status == 'all') return _reservations.length;
    return _reservations.where((r) => r['status'] == status).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reservas dos Meus Locais'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Column(
        children: [
          // Filtros
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Filtrar por Status:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('all', 'Todas (${_getReservationCount('all')})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('pendente', 'Pendentes (${_getReservationCount('pendente')})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('confirmed', 'Confirmadas (${_getReservationCount('confirmed')})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('cancelled', 'Canceladas (${_getReservationCount('cancelled')})'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          const Divider(),
          
          // Lista de reservas
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage.isNotEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 64,
                              color: Colors.red[300],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _errorMessage,
                              style: const TextStyle(fontSize: 18, color: Colors.red),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _loadReservations,
                              child: const Text('Tentar novamente'),
                            ),
                          ],
                        ),
                      )
                    : _filteredReservations.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.book_outlined,
                                  size: 64,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _filterStatus == 'all' 
                                      ? 'Nenhuma reserva encontrada'
                                      : 'Nenhuma reserva ${_filterStatus} encontrada',
                                  style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadReservations,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _filteredReservations.length,
                              itemBuilder: (context, index) {
                                final reservation = _filteredReservations[index];
                                final statusInfo = _getStatusInfo(reservation['status']);
                                final images = reservation['location_images'] as List? ?? [];
                                final displayImages = images.isNotEmpty
                                    ? images.map((image) {
                                        if (image.toString().startsWith('http')) return image.toString();
                                        return '$baseUrl${image.toString()}';
                                      }).toList()
                                    : ['https://via.placeholder.com/400x200?text=Sem+Imagem'];

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 16),
                                  elevation: 4,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Carrossel de imagens
                                      SizedBox(
                                        height: 200,
                                        child: OwnerReservationImageCarousel(images: displayImages),
                                      ),
                                      
                                      Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            // Local e cliente
                                            Row(
                                              children: [
                                                const Icon(Icons.location_on, size: 20, color: Colors.blue),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    reservation['location_name'] ?? 'Local sem nome',
                                                    style: const TextStyle(
                                                      fontSize: 18,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            
                                            const SizedBox(height: 8),
                                            
                                            if (reservation['location_address'] != null)
                                              Padding(
                                                padding: const EdgeInsets.only(left: 28),
                                                child: Text(
                                                  reservation['location_address'],
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    color: Colors.grey[600],
                                                  ),
                                                ),
                                              ),
                                            
                                            const SizedBox(height: 16),
                                            
                                            // Informações da reserva
                                            Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: Colors.grey[50],
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: Colors.grey[200]!),
                                              ),
                                              child: Column(
                                                children: [
                                                  Row(
                                                    children: [
                                                      const Icon(Icons.calendar_today, size: 16),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        'Data: ${reservation['date']}',
                                                        style: const TextStyle(fontWeight: FontWeight.w500),
                                                      ),
                                                    ],
                                                  ),
                                                  
                                                  const SizedBox(height: 8),
                                                  
                                                  Row(
                                                    children: [
                                                      const Icon(Icons.access_time, size: 16),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        'Horário: ${reservation['start_time']} - ${reservation['end_time']}',
                                                        style: const TextStyle(fontWeight: FontWeight.w500),
                                                      ),
                                                    ],
                                                  ),
                                                  
                                                  const SizedBox(height: 8),
                                                  
                                                  Row(
                                                    children: [
                                                      const Icon(Icons.access_time_filled, size: 16),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        'Criada em: ${reservation['created_at']?.split('T')[0] ?? 'N/A'}',
                                                        style: const TextStyle(fontWeight: FontWeight.w500),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            
                                            const SizedBox(height: 12),
                                            
                                            // Status
                                            Row(
                                              children: [
                                                Icon(
                                                  statusInfo['icon'],
                                                  color: statusInfo['color'],
                                                  size: 20,
                                                ),
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: statusInfo['color'].withOpacity(0.1),
                                                    borderRadius: BorderRadius.circular(12),
                                                    border: Border.all(
                                                      color: statusInfo['color'].withOpacity(0.3),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    statusInfo['text'],
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      color: statusInfo['color'],
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            
                                            // Informações adicionais para canceladas
                                            if (reservation['cancelled_at'] != null) ...[
                                              const SizedBox(height: 8),
                                              Row(
                                                children: [
                                                  const Icon(Icons.info_outline, size: 16, color: Colors.grey),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    'Cancelada em: ${reservation['cancelled_at']?.split('T')[0] ?? 'N/A'}',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.grey[600],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _filterStatus == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filterStatus = value;
        });
      },
      selectedColor: Colors.blue.withOpacity(0.2),
      backgroundColor: Colors.grey[100],
    );
  }
}

class OwnerReservationImageCarousel extends StatefulWidget {
  final List<String> images;

  const OwnerReservationImageCarousel({
    super.key,
    required this.images,
  });

  @override
  State<OwnerReservationImageCarousel> createState() => _OwnerReservationImageCarouselState();
}

class _OwnerReservationImageCarouselState extends State<OwnerReservationImageCarousel> {
  int _currentIndex = 0;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        PageView.builder(
          controller: _pageController,
          onPageChanged: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          itemCount: widget.images.length,
          itemBuilder: (context, index) {
            return Container(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                image: DecorationImage(
                  image: NetworkImage(widget.images[index]),
                  fit: BoxFit.cover,
                ),
              ),
            );
          },
        ),
        
        if (widget.images.length > 1) ...[
          // Botão anterior
          Positioned(
            left: 8,
            top: 0,
            bottom: 0,
            child: IconButton(
              onPressed: () {
                if (_currentIndex > 0) {
                  _pageController.previousPage(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                  );
                }
              },
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back_ios, color: Colors.white),
              ),
            ),
          ),
          
          // Botão próximo
          Positioned(
            right: 8,
            top: 0,
            bottom: 0,
            child: IconButton(
              onPressed: () {
                if (_currentIndex < widget.images.length - 1) {
                  _pageController.nextPage(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                  );
                }
              },
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_forward_ios, color: Colors.white),
              ),
            ),
          ),
          
          // Indicadores de página
          Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: widget.images.asMap().entries.map((entry) {
                return Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _currentIndex == entry.key
                        ? Colors.white
                        : Colors.white.withOpacity(0.5),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }
}