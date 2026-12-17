import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import 'package:beepgo_customer/utils/app_theme.dart';
import 'package:beepgo_customer/gui/widgets/beepgo_app_header.dart';
import 'package:beepgo_customer/view_models/this_application_view_model.dart';
import 'create_ticket_screen.dart';
import 'my_tickets_screen.dart';
import 'ticket_detail_screen.dart';

class SupportHomeScreen extends StatefulWidget {
  const SupportHomeScreen({super.key});

  @override
  State<SupportHomeScreen> createState() => _SupportHomeScreenState();
}

class _SupportHomeScreenState extends State<SupportHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      vm.loadCustomerTickets(status: 'all', page: 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ThisApplicationViewModel>(
      builder: (context, vm, child) {
        final tickets = vm.customerTickets;
        final hasActive = tickets.any((t) => ['new', 'open', 'in_progress', 'waiting_customer', 'waiting_internal', 'escalated'].contains(t.statusKey));

        return Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: BeepGoAppHeader(
            title: Localizations.localeOf(context).languageCode == 'ar' ? 'الدعم والشكاوى' : 'Support & Complaints',
            showBackButton: true,
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              await vm.loadCustomerTickets(status: 'all', page: 1);
            },
            color: AppTheme.primary,
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              children: [
                // Hero Banner
                Container(
                  padding: EdgeInsets.all(18.r),
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(16.r),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primary.withOpacity(0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'نحن هنا لمساعدتك',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 6.h),
                            Text(
                              'فريق خدمة عملاء BeepGo جاهز للرد على استفساراتكم وحل أي شكاوى ومتابعتها حتى اكتمالها.',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.85),
                                fontSize: 12.sp,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Container(
                        padding: EdgeInsets.all(12.r),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.headset_mic_rounded,
                          color: AppTheme.gold,
                          size: 30.sp,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 20.h),

                // Quick Action Cards
                Text(
                  'الخدمات السريعة',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
                SizedBox(height: 12.h),

                Row(
                  children: [
                    // Card 1: Create Ticket
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const CreateTicketScreen()),
                          );
                        },
                        borderRadius: BorderRadius.circular(16.r),
                        child: Container(
                          padding: EdgeInsets.all(16.r),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(color: AppTheme.lightGrey),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: EdgeInsets.all(10.r),
                                decoration: BoxDecoration(
                                  color: AppTheme.primary.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Icon(Icons.add_comment_rounded, color: AppTheme.primary, size: 24.sp),
                              ),
                              SizedBox(height: 12.h),
                              Text(
                                'تذكرة جديدة',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                'إرسال شكوى أو استفسار',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: AppTheme.normalGrey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),

                    // Card 2: My Tickets
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const MyTicketsScreen()),
                          );
                        },
                        borderRadius: BorderRadius.circular(16.r),
                        child: Container(
                          padding: EdgeInsets.all(16.r),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(
                              color: hasActive ? const Color(0xFFF87171) : AppTheme.lightGrey,
                              width: hasActive ? 1.5 : 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(10.r),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE0F2FE),
                                      borderRadius: BorderRadius.circular(12.r),
                                    ),
                                    child: Icon(Icons.confirmation_number_outlined, color: const Color(0xFF0369A1), size: 24.sp),
                                  ),
                                  if (tickets.isNotEmpty)
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                                      decoration: BoxDecoration(
                                        color: hasActive ? const Color(0xFFDC2626) : AppTheme.primary,
                                        borderRadius: BorderRadius.circular(10.r),
                                      ),
                                      child: Text(
                                        '${tickets.length}',
                                        style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                    ),
                                ],
                              ),
                              SizedBox(height: 12.h),
                              Text(
                                'تذاكري',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primary,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                'متابعة الردود والحالات',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: AppTheme.normalGrey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 24.h),

                // Recent Tickets Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'آخر التذاكر والمتابعات',
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primary,
                      ),
                    ),
                    if (tickets.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const MyTicketsScreen()),
                          );
                        },
                        child: Text(
                          'عرض الكل',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 8.h),

                if (vm.customerTicketsLoadingState.inLoading() && tickets.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: CircularProgressIndicator(color: AppTheme.primary),
                    ),
                  )
                else if (tickets.isEmpty)
                  Container(
                    padding: EdgeInsets.all(20.r),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(color: AppTheme.lightGrey),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.inbox_outlined, size: 40.sp, color: AppTheme.normalGrey),
                        SizedBox(height: 8.h),
                        Text(
                          'لا توجد تذاكر أو شكاوى سابقة',
                          style: TextStyle(fontSize: 13.sp, color: AppTheme.normalGrey, fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 12.h),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const CreateTicketScreen()),
                            );
                          },
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('إنشاء أول تذكرة'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.primary,
                            side: BorderSide(color: AppTheme.gold),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...tickets.take(3).map((t) {
                    return Container(
                      margin: EdgeInsets.only(bottom: 10.h),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: t.statusKey == 'waiting_customer' ? const Color(0xFFF87171) : AppTheme.lightGrey,
                        ),
                      ),
                      child: ListTile(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => TicketDetailScreen(ticketId: t.id)),
                          );
                        },
                        title: Text(
                          t.subject,
                          style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.black87),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${t.ticketCode} • ${t.categoryLabel}',
                          style: TextStyle(fontSize: 11.sp, color: AppTheme.normalGrey),
                        ),
                        trailing: Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: t.statusBgColor,
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Text(
                            t.customerStatusLabel,
                            style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.bold, color: t.statusTextColor),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }
}
