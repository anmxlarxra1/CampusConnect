import SwiftUI

/// Sign-in and registration screen.
///
/// Notice the View holds almost no logic: text fields are *bound* (`$viewModel.email`)
/// to the ViewModel, and the button just calls `viewModel.submit()`.
struct AuthView: View {
    @State private var viewModel: AuthViewModel
    private let isDemo: Bool

    init(session: AppSession) {
        _viewModel = State(initialValue: AuthViewModel(session: session))
        isDemo = session.isDemo
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                formCard
                    .padding(.horizontal, Spacing.md)
                    .offset(y: -Spacing.xl)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .ignoresSafeArea(edges: .top)
        .ccScreenBackground()
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: viewModel.mode)
    }

    // MARK: Hero

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient.ccBrand
            // Decorative circles for depth
            Circle().fill(.white.opacity(0.08)).frame(width: 260).offset(x: 220, y: -120)
            Circle().fill(.white.opacity(0.06)).frame(width: 180).offset(x: -60, y: -40)

            VStack(alignment: .leading, spacing: Spacing.sm) {
                AppLogo(size: 64)
                Text("CampusConnect")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text("Your campus community — posts, events and lost & found, all in one place.")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxl + Spacing.md)
        }
        .frame(height: 360)
        .clipped()
    }

    // MARK: Form

    private var formCard: some View {
        VStack(spacing: Spacing.lg) {
            Picker("Mode", selection: Binding(get: { viewModel.mode }, set: { viewModel.switchMode(to: $0) })) {
                ForEach(AuthViewModel.Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            VStack(spacing: Spacing.sm) {
                if viewModel.mode == .register {
                    CCTextField(icon: "person.fill", placeholder: "Full name", text: $viewModel.fullName,
                                error: viewModel.fieldErrors[.fullName], contentType: .name, capitalization: .words)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                CCTextField(icon: "envelope.fill", placeholder: "University email", text: $viewModel.email,
                            error: viewModel.fieldErrors[.email], keyboard: .emailAddress,
                            contentType: .emailAddress, capitalization: .never)
                CCTextField(icon: "lock.fill", placeholder: "Password", text: $viewModel.password, isSecure: true,
                            error: viewModel.fieldErrors[.password],
                            contentType: viewModel.mode == .register ? .newPassword : .password, capitalization: .never)

                if viewModel.mode == .register {
                    registerExtras
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }

            if let error = viewModel.errorMessage {
                MessageBanner(text: error, icon: "exclamationmark.circle.fill", tint: .ccDanger)
            }
            if let info = viewModel.infoMessage {
                MessageBanner(text: info, icon: "envelope.badge.fill", tint: .ccSuccess)
            }

            PrimaryButton(
                title: viewModel.mode == .signIn ? "Sign In" : "Create Account",
                icon: viewModel.mode == .signIn ? "arrow.right" : "sparkles",
                isLoading: viewModel.isLoading
            ) {
                Task { await viewModel.submit() }
            }

            if isDemo { demoFooter }
        }
        .ccCard(padding: Spacing.lg, radius: Radius.xl)
    }

    private var registerExtras: some View {
        VStack(spacing: Spacing.sm) {
            HStack {
                Label("Department", systemImage: "building.columns.fill")
                    .foregroundStyle(Color.ccTextSecondary)
                Spacer()
                Picker("Department", selection: $viewModel.department) {
                    ForEach(Department.all, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
            }
            .padding(.horizontal, Spacing.md)
            .frame(height: 52)
            .background(Color.ccElevated, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Label("Academic year", systemImage: "calendar.badge.clock")
                    .font(.subheadline)
                    .foregroundStyle(Color.ccTextSecondary)
                Picker("Academic year", selection: $viewModel.academicYear) {
                    ForEach(AcademicYear.all, id: \.self) { year in
                        Text(year == 5 ? "PG" : "Y\(year)").tag(year)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(Spacing.md)
            .background(Color.ccElevated, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
        }
    }

    private var demoFooter: some View {
        VStack(spacing: Spacing.sm) {
            DemoModeBadge()
            Button {
                viewModel.fillDemoAccount()
            } label: {
                Label("Use demo student account", systemImage: "person.badge.key.fill")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Color.ccBrand)
        }
        .padding(.top, Spacing.xs)
    }
}

struct MessageBanner: View {
    let text: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.xs) {
            Image(systemName: icon)
            Text(text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(tint)
        .padding(Spacing.sm)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
        .transition(.opacity)
    }
}
