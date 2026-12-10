import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/model/customer_ticket.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'create_ticket_screen.dart';
import 'ticket_detail_screen.dart';

class MyTicketsScreen extends StatefulWidget {
  final String initialStatus;

  const MyTicketsScreen({
    super.key,
    this.initialStatus = 'all',
  });

  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen> {
  late String _currentStatus;
  final TextEditingController _searchController = TextEditingController();

  final List<Map<String, String>> _statusTabs = [
    {'key': 'all', 'label': 'الكل'},
    {'key': 'in_progress', 'label': 'قيد المتابعة'},
    {'key': 'waiting_customer', 'label': 'نحتاج ردك'},
    {'key': 'resolved', 'label': 'تم الحل'},
    {'key': 'closed', 'label': 'مغلق'},
  ];

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.initialStatus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTickets();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadTickets() {
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    vm.loadCustomerTickets(
      status: _currentStatus,
      search: _searchController.text.trim().isNotEmpty ? _searchController.text.trim() : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, vm, child) {
        final isLoading = vm.customerTicketsLoadingState.inLoading();
        final tickets = vm.customerTickets;

        return Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: const BeepGoAppHeader(
            title: 'تذاكري والشكاوى',
            showBackButton: true,
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const CreateTicketScreen()),
              );
              _loadTickets();
            },
            backgroundColor: AppTheme.gold,
            icon: const Icon(Icons.add_rounded, color: AppTheme.primary),
            label: Text(
              'تذكرة جديدة',
              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: AppTheme.primary),
            ),
          ),
          body: Column(
            children: [
              // Search input
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 8.h),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(color: AppTheme.lightGrey),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    onSubmitted: (_) => _loadTickets(),
                    textInputAction: TextInputAction.search,
                    style: TextStyle(fontSize: 14.sp),
                    decoration: InputDecoration(
                      hintText: 'ابحث برقم التذكرة أو الموضوع...',
                      hintStyle: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey),
                      prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primary),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                _loadTickets();
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                    ),
                  ),
                ),
              ),

              // Filter Chips
              SizedBox(
                height: 44.h,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  itemCount: _statusTabs.length,
                  separatorBuilder: (_, __) => SizedBox(width: 8.w),
                  itemBuilder: (context, index) {
                    final tab = _statusTabs[index];
                    final isSelected = tab['key'] == _currentStatus;
                    final isWaitingCustomer = tab['key'] == 'waiting_customer';

                    return ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isWaitingCustomer) ...[
                            Container(
                              width: 8.r,
                              height: 8.r,
                              decoration: const BoxDecoration(
                                color: Color(0xFFDC2626),
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: 6.w),
                          ],
                          Text(tab['label']!),
                        ],
                      ),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _currentStatus = tab['key']!;
                          });
                          _loadTickets();
                        }
                      },
                      labelStyle: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: AppTheme.primary,
                      ),
                      selectedColor: AppTheme.gold,
                      backgroundColor: Colors.white,
                      elevation: isSelected ? 2 : 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20.r),
                        side: BorderSide(
                          color: isSelected ? AppTheme.gold : AppTheme.lightGrey,
                        ),
                      ),
                    );
                  },
                ),
              ),
              SizedBox(height: 8.h),

              // Ticket list
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => _loadTickets(),
                  color: AppTheme.primary,
                  child: isLoading
                      ? const Center(
                          child: CircularProgressIndicator(color: AppTheme.primary),
                        )
                      : tickets.isEmpty
                          ? _buildEmptyState()
                          : ListView.separated(
                              padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 80.h),
                              itemCount: tickets.length,
                              separatorBuilder: (_, __) => SizedBox(height: 12.h),
                              itemBuilder: (context, index) {
                                return _buildTicketCard(tickets[index]);
                              },
                            ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(32.r),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(20.r),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.confirmation_number_outlined,
                size: 56.sp,
                color: AppTheme.normalGrey,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              'لا توجد تذاكر حالياً',
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
                color: AppTheme.primary,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'عند إرسال أي استفسار أو شكوى ستظهر جميع تفاصيلها ومتابعتها هنا.',
              style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey, height: 1.4),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 20.h),
            ElevatedButton.icon(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CreateTicketScreen()),
                );
                _loadTickets();
              },
              icon: const Icon(Icons.add, color: AppTheme.primary),
              label: const Text('إنشاء تذكرة جديدة', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.gold,
          foregroundColor: AppTheme.primary,
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTicketCard(CustomerTicketSummary ticket) {
    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TicketDetailScreen(ticketId: ticket.id),
          ),
        );
        _loadTickets();
      },
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: ticket.statusKey == 'waiting_customer' ? const Color(0xFFF87171) : AppTheme.lightGrey,
            width: ticket.statusKey == 'waiting_customer' ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row: Ticket code + Status badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Text(
                    ticket.ticketCode,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: ticket.statusBgColor,
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    ticket.customerStatusLabel,
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                      color: ticket.statusTextColor,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),

            // Subject
            Text(
              ticket.subject,
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: 8.h),

            // Category + Linked info
            Row(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: AppTheme.gold.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: Text(
                    ticket.categoryLabel,
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
                if (ticket.routeName != null) ...[
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      '• ${ticket.routeName}',
                      style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ] else if (ticket.refundCode != null) ...[
                  SizedBox(width: 8.w),
                  Text(
                    '• طلب ${ticket.refundCode}',
                    style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                  ),
                ],
              ],
            ),

            // Latest message excerpt
            if (ticket.latestMessageText != null && ticket.latestMessageText!.isNotEmpty) ...[
              SizedBox(height: 10.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Row(
                  children: [
                    Icon(
                      ticket.latestMessageSender == 'customer' ? Icons.reply_rounded : Icons.support_agent_rounded,
                      size: 14.sp,
                      color: AppTheme.normalGrey,
                    ),
                    SizedBox(width: 6.w),
                    Expanded(
                      child: Text(
                        ticket.latestMessageText!,
                        style: TextStyle(fontSize: 11.sp, color: Colors.black87),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            SizedBox(height: 10.h),
            Divider(color: AppTheme.lightGrey, height: 1),
            SizedBox(height: 8.h),

            // Bottom date + action hint
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (ticket.createdAt != null)
                  Text(
                    ticket.createdAt!,
                    style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                  ),
                Row(
                  children: [
                    Text(
                      'عرض التفاصيل',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded, size: 12.sp, color: AppTheme.primary),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
